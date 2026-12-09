"""Verificação das funções do S6, isolado do A6 (P3 / SIS-1). Roda DENTRO da imagem do S6 (--network host).

Uso: python verificar_s6.py --bootstrap HOST:PORTA --lexico-a6 lexicon_a6.json --versao lexicon-a6-1.3
                            [--lexico-s6 lexicon_parquet] [--completo] [--prazo 60] [--saida pasta]

Manda comandos ao S6 direto pelo Kafka (producer "P3", session_id p3-verif-<hora>), como o A6 mandaria, e
confere cada resposta (ods.s6.synthesis.reply, pelo correlation_id) e cada trajetória
(ods.s6.synthesis.trajectory, pelo trajectory_id) com o validador da própria INV-2
(ods_bus.envelope.validate_message). Casos tirados do bus_service.py e do ods_bus/client.py do S6:
glosa conhecida, mistura com desconhecida, só desconhecidas, léxico errado, speed_factor, marcador facial,
comando repetido (idempotência) e comando para outro alvo. A cobertura do léxico do A6 é conferida sem
Kafka (o léxico que o S6 carrega × o lexicon_a6.json). --completo: uma síntese por glosa do S6.

Efeito colateral: o A6 de pé também recebe as respostas e as trajetórias (a tela mostra a última).
Imprime uma linha por verificação, que o a6.sh lê:  V <id> <PASSOU|FALHOU|AVISO> <o que>|<detalhe>
"""
from __future__ import annotations

import argparse
import json
import sys
import time
import unicodedata
import uuid
from pathlib import Path

from confluent_kafka import Consumer, Producer, TopicPartition
from ods_bus.envelope import build_message, validate_message

CMD = "ods.s6.synthesis.command"
RPL = "ods.s6.synthesis.reply"
TRAJ = "ods.s6.synthesis.trajectory"
INEXISTENTE = "P3GLOSAINEXISTENTE"


def norm(t: str) -> str:
    d = unicodedata.normalize("NFD", t)
    return "".join(c for c in d if unicodedata.category(c) != "Mn").upper().strip()


def res(vid, r, oque, det=""):
    det = " ".join(str(det).split())[:300]
    print(f"V {vid} {r} {oque}|{det}", flush=True)


class Bus:
    """Produtor + leitor das respostas e trajetórias a partir do fim atual dos tópicos."""

    def __init__(self, bootstrap: str, sessao: str, saida: Path | None):
        self.sessao = sessao
        self.saida = saida
        self.prod = Producer({"bootstrap.servers": bootstrap, "linger.ms": 5})
        self.cons = Consumer({
            "bootstrap.servers": bootstrap,
            "group.id": f"P3-verificar-s6-{uuid.uuid4().hex[:8]}",
            "enable.auto.commit": False,
            "fetch.message.max.bytes": 10_485_760,
            "max.partition.fetch.bytes": 10_485_760,
        })
        tps = []
        for t in (RPL, TRAJ):
            md = self.cons.list_topics(t, timeout=10).topics.get(t)
            if md is None or md.error is not None:
                raise SystemExit(f"tópico {t} não existe em {bootstrap}")
            for p in md.partitions:
                _, hi = self.cons.get_watermark_offsets(TopicPartition(t, p), timeout=10)
                tps.append(TopicPartition(t, p, hi))
        self.cons.assign(tps)
        self.respostas: dict[str, list[dict]] = {}
        self.trajetorias: dict[str, tuple[dict, int]] = {}

    def comando(self, payload: dict, target: str = "S6", message_id: str | None = None) -> dict:
        msg = build_message(message_type="command", schema=CMD, producer="P3", payload=payload,
                            profile="CMD", target=target, session_id=self.sessao)
        if message_id:
            msg["message_id"] = message_id
        self.prod.produce(CMD, key=msg["message_id"].encode(), value=json.dumps(msg).encode())
        self.prod.flush(10)
        return msg

    def ler(self, segundos: float):
        fim = time.time() + segundos
        while time.time() < fim:
            m = self.cons.poll(0.5)
            if m is None or m.error():
                continue
            try:
                d = json.loads(m.value())
            except Exception:
                continue
            if self.saida:
                with open(self.saida / f"{m.topic()}.jsonl", "a", encoding="utf-8") as f:
                    f.write(m.value().decode("utf-8", "replace") + "\n")
            if m.topic() == RPL and d.get("correlation_id"):
                self.respostas.setdefault(d["correlation_id"], []).append(d)
            elif m.topic() == TRAJ:
                tid = (d.get("payload") or {}).get("trajectory_id")
                if tid:
                    self.trajetorias[tid] = (d, len(m.value()))

    def esperar(self, mid: str, prazo: float, n: int = 1) -> list[dict]:
        fim = time.time() + prazo
        while time.time() < fim and len(self.respostas.get(mid, [])) < n:
            self.ler(1.0)
        return self.respostas.get(mid, [])

    def esperar_traj(self, tid: str, prazo: float):
        fim = time.time() + prazo
        while time.time() < fim and tid not in self.trajetorias:
            self.ler(1.0)
        return self.trajetorias.get(tid)


def payload(glosas, versao, speed=1.0, markers=None):
    return {"glosses": glosas, "speed_factor": speed, "markers": markers or [], "lexicon_version": versao}


def erro_de(r: dict) -> str:
    p = r.get("payload") or {}
    return str((p.get("error") or {}).get("code") or "-")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--bootstrap", required=True)
    ap.add_argument("--lexico-a6", required=True)
    ap.add_argument("--versao", required=True)
    ap.add_argument("--lexico-s6", default="lexicon_parquet")
    ap.add_argument("--completo", action="store_true")
    ap.add_argument("--prazo", type=float, default=60)
    ap.add_argument("--saida")
    a = ap.parse_args()
    saida = Path(a.saida) if a.saida else None
    if saida:
        saida.mkdir(parents=True, exist_ok=True)

    # ---- léxico: o que o S6 carrega × o que o A6 pede (sem Kafka)
    labels_s6 = sorted(p.stem.split("-", 1)[1] for p in Path(a.lexico_s6).glob("*.parquet"))
    try:
        from s6_pipeline import load_lexicon  # o mesmo carregador do serviço
        labels_s6 = sorted(load_lexicon(a.lexico_s6))
    except Exception as exc:  # cai para os nomes dos arquivos
        print(f"(léxico do S6 pelos nomes dos arquivos: {exc})", file=sys.stderr)
    s6n = {norm(x) for x in labels_s6}
    lex_a6 = json.load(open(a.lexico_a6, encoding="utf-8"))
    glosas_a6 = [norm(s["gloss"] if isinstance(s, dict) else s) for s in lex_a6.get("signs", [])]
    faltam = [g for g in glosas_a6 if g not in s6n]
    if not labels_s6:
        res("V-S6L", "FALHOU", "léxico do S6 carregado", f"nenhum parquet em {a.lexico_s6}")
        return
    det = (f"S6 sintetiza {len(glosas_a6) - len(faltam)} das {len(glosas_a6)} glosas do A6 "
           f"({lex_a6.get('lexicon_version')}); fora: {len(faltam)}")
    if faltam:
        res("V-S6L", "AVISO", "léxico do A6 coberto pelo S6", det + ": " + ", ".join(faltam[:12]) + (" …" if len(faltam) > 12 else ""))
    else:
        res("V-S6L", "PASSOU", "léxico do A6 coberto pelo S6", det)
    if saida:
        (saida / "lexico-s6-x-a6.json").write_text(json.dumps(
            {"s6": labels_s6, "a6": glosas_a6, "a6_fora_do_s6": faltam}, ensure_ascii=False, indent=1))

    conhecidas = [g for g in ("ALUNO", "BANCO") if g in s6n] or [norm(x) for x in labels_s6[:2]]
    g1 = conhecidas[0]
    g2 = conhecidas[-1]
    sessao = "p3-verif-" + time.strftime("%Y%m%d-%H%M%S")
    bus = Bus(a.bootstrap, sessao, saida)
    print(f"(sessão {sessao}; glosas de teste {g1}, {g2})", file=sys.stderr)

    # ---- 1. glosa conhecida: resposta OK, contrato RPL, trajetória EV-SERVICO
    c1 = bus.comando(payload([g1], a.versao))
    r = bus.esperar(c1["message_id"], a.prazo)
    p1 = {}
    if not r:
        res("V-S6A", "FALHOU", f"síntese de 1 glosa ({g1})", f"nenhuma resposta em {a.prazo:.0f}s (o S6 está ouvindo? ./a6.sh log s6)")
    else:
        ok, motivo = validate_message(r[0], schema=RPL, profile="RPL")
        p1 = r[0].get("payload") or {}
        segs = [s.get("sign") for s in p1.get("segments") or [] if not s.get("is_transition")]
        fc, fps, dur = p1.get("frame_count") or 0, p1.get("fps") or 0, p1.get("duration_ms")
        dur_ok = fps and dur is not None and abs(dur - fc / fps * 1000) <= 1
        if ok and r[0].get("producer") == "S6" and p1.get("status") == "OK" and fc > 0 and p1.get("trajectory_id") \
                and segs == [g1] and dur_ok and p1.get("unknown_signs") == []:
            res("V-S6A", "PASSOU", f"síntese de 1 glosa ({g1})",
                f"OK; {fc} quadros a {fps} fps = {dur} ms; segmento {segs}; contrato RPL ok; trajectory_id {p1['trajectory_id']}")
        else:
            res("V-S6A", "FALHOU", f"síntese de 1 glosa ({g1})",
                f"contrato {ok} ({motivo}); producer {r[0].get('producer')}; status {p1.get('status')} {erro_de(r[0])}; "
                f"{fc} quadros, fps {fps}, duration {dur}; segmentos {segs}; unknown {p1.get('unknown_signs')}")

    tid = p1.get("trajectory_id")
    if tid:
        t = bus.esperar_traj(tid, 20)
        if not t:
            res("V-S6T", "FALHOU", "trajetória publicada (EV-SERVICO)", f"{tid} não apareceu em {TRAJ} em 20 s")
        else:
            ev, tam = t
            ok, motivo = validate_message(ev, schema=TRAJ, profile="EV-SERVICO")
            tp = ev.get("payload") or {}
            fr = tp.get("frames") or []
            idx_ok = [f.get("frame_index") for f in fr] == list(range(len(fr)))
            chaves = sorted(fr[0].keys()) if fr else []
            if ok and ev.get("producer") == "S6" and len(fr) == tp.get("frame_count") == p1.get("frame_count") \
                    and idx_ok and ev.get("session_id") == sessao and tp.get("coordinates") == "NORMALIZED":
                res("V-S6T", "PASSOU", "trajetória publicada (EV-SERVICO)",
                    f"{len(fr)} quadros (= reply), frame_index 0..{len(fr) - 1}, sessão do comando, {tam // 1024} KB no Kafka; chaves do quadro: {', '.join(chaves)}")
            else:
                res("V-S6T", "FALHOU", "trajetória publicada (EV-SERVICO)",
                    f"contrato {ok} ({motivo}); producer {ev.get('producer')}; quadros {len(fr)} × frame_count {tp.get('frame_count')} × reply {p1.get('frame_count')}; "
                    f"frame_index em ordem {idx_ok}; sessão {ev.get('session_id')} (esperada {sessao}); coordinates {tp.get('coordinates')}")

    # ---- 2. mistura com glosa desconhecida: OK, unknown_signs, segmentos só das conhecidas
    c2 = bus.comando(payload([g1, INEXISTENTE, g2], a.versao))
    r = bus.esperar(c2["message_id"], a.prazo)
    if not r:
        res("V-S6U", "FALHOU", "glosa desconhecida não derruba o pedido", "sem resposta")
    else:
        p = r[0].get("payload") or {}
        segs = [s.get("sign") for s in p.get("segments") or [] if not s.get("is_transition")]
        trans = sum(1 for s in p.get("segments") or [] if s.get("is_transition"))
        if p.get("status") == "OK" and p.get("unknown_signs") == [INEXISTENTE] and segs == [g1, g2]:
            res("V-S6U", "PASSOU", "glosa desconhecida não derruba o pedido",
                f"OK; unknown_signs {p['unknown_signs']}; sinais {segs} com {trans} transição(ões); {p.get('frame_count')} quadros")
        else:
            res("V-S6U", "FALHOU", "glosa desconhecida não derruba o pedido",
                f"status {p.get('status')} {erro_de(r[0])}; unknown {p.get('unknown_signs')}; sinais {segs}")

    # ---- 3. erros controlados (status ERROR com o código certo, sem trajetória)
    casos = [
        ("V-S6E1", "só glosas desconhecidas → EMPTY_SEQUENCE", payload([INEXISTENTE], a.versao), "EMPTY_SEQUENCE"),
        ("V-S6E2", "léxico de outra versão → UNKNOWN_LEXICON_VERSION", payload([g1], "lexicon-p3-inexistente"), "UNKNOWN_LEXICON_VERSION"),
        ("V-S6E3", "speed_factor 0 → INVALID_REQUEST", payload([g1], a.versao, speed=0), "INVALID_REQUEST"),
        ("V-S6E4", "marcador fora do conjunto → INVALID_REQUEST",
         payload([g1], a.versao, markers=[{"marker": "P3_INEXISTENTE", "from_gloss_index": 0, "to_gloss_index": 0}]), "INVALID_REQUEST"),
    ]
    for vid, oque, pl, codigo in casos:
        c = bus.comando(pl)
        r = bus.esperar(c["message_id"], a.prazo)
        if not r:
            res(vid, "FALHOU", oque, "sem resposta (o S6 caiu? ./a6.sh log s6)")
            continue
        ok, motivo = validate_message(r[0], schema=RPL, profile="RPL")
        p = r[0].get("payload") or {}
        if ok and p.get("status") == "ERROR" and erro_de(r[0]) == codigo:
            res(vid, "PASSOU", oque, f"ERROR {codigo}: {(p.get('error') or {}).get('message', '')}")
        else:
            res(vid, "FALHOU", oque, f"contrato {ok} ({motivo}); status {p.get('status')}, código {erro_de(r[0])} (esperado {codigo})")

    # ---- 4. speed_factor 2: mesmos quadros, fps dobrado, duração pela metade
    c = bus.comando(payload([g1], a.versao, speed=2.0))
    r = bus.esperar(c["message_id"], a.prazo)
    if not r or not p1:
        res("V-S6V", "FALHOU", "speed_factor 2,0 acelera a trajetória", "sem resposta" if not r else "sem a síntese de referência (V-S6A)")
    else:
        p = r[0].get("payload") or {}
        if p.get("status") == "OK" and p.get("frame_count") == p1.get("frame_count") \
                and abs((p.get("fps") or 0) - 2 * (p1.get("fps") or 0)) < 1e-6 \
                and abs((p.get("duration_ms") or 0) - (p1.get("duration_ms") or 0) / 2) <= 1:
            res("V-S6V", "PASSOU", "speed_factor 2,0 acelera a trajetória",
                f"fps {p1.get('fps')} → {p.get('fps')}; {p1.get('duration_ms')} → {p.get('duration_ms')} ms; {p.get('frame_count')} quadros")
        else:
            res("V-S6V", "FALHOU", "speed_factor 2,0 acelera a trajetória",
                f"status {p.get('status')}; fps {p1.get('fps')} → {p.get('fps')}; ms {p1.get('duration_ms')} → {p.get('duration_ms')}; quadros {p1.get('frame_count')} → {p.get('frame_count')}")

    # ---- 5. marcador facial válido sobre as duas glosas
    c = bus.comando(payload([g1, g2], a.versao, markers=[{"marker": "NEGACAO", "from_gloss_index": 0, "to_gloss_index": 1}]))
    r = bus.esperar(c["message_id"], a.prazo)
    if not r:
        res("V-S6M", "FALHOU", "marcador facial (NEGACAO) na resposta", "sem resposta")
    else:
        p = r[0].get("payload") or {}
        fm = p.get("facial_markers") or []
        segs = [s for s in p.get("segments") or [] if not s.get("is_transition")]
        if p.get("status") == "OK" and len(fm) == 1 and fm[0].get("marker") == "NEGACAO" and segs \
                and fm[0].get("start_ms") == segs[0].get("start_ms") and fm[0].get("end_ms") == segs[-1].get("end_ms"):
            res("V-S6M", "PASSOU", "marcador facial (NEGACAO) na resposta", f"{fm[0]} cobre os 2 sinais")
        else:
            res("V-S6M", "FALHOU", "marcador facial (NEGACAO) na resposta", f"status {p.get('status')} {erro_de(r[0])}; facial_markers {fm}")

    # ---- 6. idempotência: o mesmo message_id de novo → a MESMA resposta, sem nova síntese
    if p1.get("trajectory_id"):
        antes = set(bus.trajetorias)
        bus.comando(payload([g1], a.versao), message_id=c1["message_id"])
        r = bus.esperar(c1["message_id"], a.prazo, n=2)
        bus.ler(3)
        novas = set(bus.trajetorias) - antes
        if len(r) >= 2 and (r[1].get("payload") or {}).get("trajectory_id") == p1["trajectory_id"] \
                and r[1].get("message_id") == r[0].get("message_id") and not novas:
            res("V-S6I", "PASSOU", "comando repetido → mesma resposta (idempotência)",
                f"reply {r[1]['message_id']} reenviada; trajectory_id {p1['trajectory_id']}; nenhuma trajetória nova")
        elif len(r) >= 2:
            res("V-S6I", "FALHOU", "comando repetido → mesma resposta (idempotência)",
                f"2ª resposta {r[1].get('message_id')} (1ª {r[0].get('message_id')}), trajectory_id {(r[1].get('payload') or {}).get('trajectory_id')}; trajetórias novas {len(novas)}")
        else:
            res("V-S6I", "FALHOU", "comando repetido → mesma resposta (idempotência)", f"sem 2ª resposta em {a.prazo:.0f}s")

    # ---- 7. comando para outro componente: o S6 não responde
    c = bus.comando(payload([g1], a.versao), target="S5")
    r = bus.esperar(c["message_id"], 10)
    if r:
        res("V-S6X", "FALHOU", "ignora comando de outro alvo (target S5)", f"respondeu: status {(r[0].get('payload') or {}).get('status')}")
    else:
        res("V-S6X", "PASSOU", "ignora comando de outro alvo (target S5)", "nenhuma resposta em 10 s")

    # ---- 8. (--completo) cada glosa do S6 sozinha
    if a.completo:
        ruins = []
        for lab in labels_s6:
            c = bus.comando(payload([lab], a.versao))
            r = bus.esperar(c["message_id"], a.prazo)
            p = (r[0].get("payload") or {}) if r else {}
            if not r or p.get("status") != "OK" or not p.get("frame_count"):
                ruins.append(f"{lab}:{p.get('status', 'sem resposta')}/{erro_de(r[0]) if r else '-'}")
        if ruins:
            res("V-S6C", "FALHOU", f"cada glosa do S6 sintetiza ({len(labels_s6)})", "; ".join(ruins))
        else:
            res("V-S6C", "PASSOU", f"cada glosa do S6 sintetiza ({len(labels_s6)})", "todas OK, com quadros")

    if tid:
        print(f"TRAJ {tid}")
    print(f"SESSAO {sessao}")
    bus.cons.close()


if __name__ == "__main__":
    main()

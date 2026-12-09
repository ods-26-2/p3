"""Verificação das funções do A6, uma a uma (P3 / SIS-1). Roda DENTRO da imagem do S6 (--network host), que
tem o confluent_kafka e o validador da INV-2.

Uso: python verificar_a6.py --url http://127.0.0.1:8086 --bootstrap HOST:PORTA --versao lexicon-a6-1.3
                            [--glosas-s6 ALUNO,BANCO] [--qwen 90] [--saida pasta]

Funções conferidas (servidor_a6.py e kafka_integration.py do A6 9b6f0fa):
  V-A6H  página do tradutor (GET /)
  V-A6E  estado (GET /api/state): léxico carregado, versão do léxico, broker
  V-A6V  vídeo da tela (GET /video/estado e /video/arquivo com Range)
  V-A6G  avatar 3D servido (GET /avatar/aluno_corrigido.glb, que cai no ybot.glb)
  V-A6P  pré-validação PT → glosas (POST /api/translate): stopwords, palavra fora do léxico, ordem
  V-A6C  comando ao S6 no Kafka, no contrato CMD da INV-2
  V-A6R  a tela recebe a trajetória REAL do S6 (kafka://…/<id> no translate ou no /api/state)
  V-A6K  consumo de ods.i4.sign pelo Kafka (sinal de alta confiança entra no contexto da sessão)
  V-A6S  sinal de baixa confiança (< 0,75) abre sugestão pendente com as alternativas
  V-A6F  marcador facial (ods.i4.facial_marker) anexado à frase da sessão
  V-A6X  escolha da sugestão (POST /sugestoes/<id>/escolher) troca a glosa
  V-A6Z  fechamento da frase por silêncio (3,5 s), ordem gramatical
  V-A6Q  frase em português pela API Qwen3 (AVISO se não vier: API externa)
  V-A6D  envelope inválido descartado (POST /api/kafka_ingest: não passa pelo Kafka)
Os sinais vão ao Kafka com producer "P3" e session_id p3-verif-<hora> (contexto separado dos sinais reais do
I4); a frase de teste é fechada pelo silêncio, sem o /api/close_sentence (que fecharia um contexto real).
Imprime:  V <id> <PASSOU|FALHOU|AVISO> <o que>|<detalhe>  e, no fim, linhas IDS para o a6.sh conferir no container.
"""
from __future__ import annotations

import argparse
import json
import sys
import time
import urllib.error
import urllib.request
import uuid
from datetime import datetime, timedelta, timezone

from confluent_kafka import Consumer, Producer, TopicPartition
from ods_bus.envelope import validate_message

CMD = "ods.s6.synthesis.command"
SIGN = "ods.i4.sign"
MARK = "ods.i4.facial_marker"


def res(vid, r, oque, det=""):
    det = " ".join(str(det).split())[:300]
    print(f"V {vid} {r} {oque}|{det}", flush=True)


def http(url, corpo=None, cab=None, prazo=30):
    dados = json.dumps(corpo).encode() if corpo is not None else None
    req = urllib.request.Request(url, data=dados, headers={"Content-Type": "application/json", **(cab or {})})
    try:
        with urllib.request.urlopen(req, timeout=prazo) as r:
            return r.status, dict(r.headers), r.read()
    except urllib.error.HTTPError as e:
        return e.code, dict(e.headers or {}), e.read()
    except Exception as e:  # conexão recusada, tempo esgotado
        return 0, {}, str(e).encode()


def js(b):
    try:
        return json.loads(b)
    except Exception:
        return None


def iso(dt):
    return dt.strftime("%Y-%m-%dT%H:%M:%S.") + f"{dt.microsecond // 1000:03d}Z"


def envelope(schema, sessao, payload, seq):
    agora = datetime.now(timezone.utc)
    return {
        "message_type": "event", "message_id": str(uuid.uuid4()), "schema": schema, "schema_version": "1.0",
        "producer": "P3", "published_at": iso(agora), "occurred_at": iso(agora), "captured_at": iso(agora),
        "source_id": "p3-verificacao", "session_id": sessao, "sequence": seq,
        "artifact_version": "p3-verificacao", "payload": payload,
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--url", required=True)
    ap.add_argument("--bootstrap", required=True)
    ap.add_argument("--versao", required=True)
    ap.add_argument("--glosas-s6", default="ALUNO,BANCO,BANHEIRO")
    ap.add_argument("--qwen", type=float, default=90)
    ap.add_argument("--saida")
    a = ap.parse_args()
    u = a.url.rstrip("/")
    g1, g2, g3 = (a.glosas_s6.split(",") + ["ALUNO", "BANCO", "BANHEIRO"])[:3]
    ids = {}

    # ---- HTTP
    st, cab, corpo = http(u + "/")
    if st == 200 and "text/html" in cab.get("Content-Type", "") and b"<html" in corpo[:2000].lower():
        res("V-A6H", "PASSOU", "página do tradutor (GET /)", f"HTTP 200, {len(corpo) // 1024} KB de HTML")
    else:
        res("V-A6H", "FALHOU", "página do tradutor (GET /)", f"HTTP {st} {cab.get('Content-Type', '')} {corpo[:80]!r}")
        print("(o A6 não responde: parei aqui)", file=sys.stderr)
        return

    def estado():
        return js(http(u + "/api/state")[2]) or {}

    e = estado()
    lex, ver, brk = e.get("lexicon_count"), e.get("lexicon_version"), e.get("kafka_broker")
    if lex and ver == a.versao and brk == a.bootstrap:
        res("V-A6E", "PASSOU", "estado (GET /api/state)", f"léxico {ver} com {lex} sinais; broker {brk}; kafka_connected {e.get('kafka_connected')} (não prova conexão)")
    else:
        res("V-A6E", "FALHOU", "estado (GET /api/state)", f"léxico {ver} (esperado {a.versao}) com {lex} sinais; broker {brk} (esperado {a.bootstrap})")

    ve = js(http(u + "/video/estado")[2]) or {}
    st, cab, corpo = http(u + "/video/arquivo", cab={"Range": "bytes=0-1023"})
    if ve.get("video") and st == 206 and len(corpo) == 1024 and cab.get("Content-Range", "").startswith("bytes 0-1023/") \
            and corpo[4:8] == b"ftyp":
        res("V-A6V", "PASSOU", "vídeo da tela (/video/estado, /video/arquivo)",
            f"{ve['video']}; Range → 206 {cab['Content-Range']} (MP4 'ftyp'); sessão {(ve.get('sessao') or {}).get('session_id', '-')}")
    else:
        res("V-A6V", "FALHOU", "vídeo da tela (/video/estado, /video/arquivo)",
            f"video {ve.get('video')}; HTTP {st}, {len(corpo)} bytes, Content-Range {cab.get('Content-Range')} (./a6.sh video)")

    st, cab, corpo = http(u + "/avatar/aluno_corrigido.glb")
    if st == 200 and corpo[:4] == b"glTF":
        res("V-A6G", "PASSOU", "avatar 3D servido (/avatar/*.glb)", f"{len(corpo) // 1024} KB, {cab.get('Content-Type')}")
    else:
        res("V-A6G", "AVISO", "avatar 3D servido (/avatar/*.glb)",
            f"HTTP {st} (o .glb padrão não foi servido; o de cada trajetória sai do Blender da imagem, A6 184228b)")

    # ---- Kafka: leitor do comando a partir do fim atual
    cons = Consumer({"bootstrap.servers": a.bootstrap, "group.id": f"P3-verificar-a6-{uuid.uuid4().hex[:8]}",
                     "enable.auto.commit": False})
    md = cons.list_topics(CMD, timeout=10).topics.get(CMD)
    tps = []
    for p in (md.partitions if md and md.error is None else {}):
        _, hi = cons.get_watermark_offsets(TopicPartition(CMD, p), timeout=10)
        tps.append(TopicPartition(CMD, p, hi))
    cons.assign(tps)

    # ---- PT → glosas → S6 (texto com stopwords, uma palavra fora do léxico e duas glosas do S6)
    texto = f"o {g1.lower()} foi ao {g2.lower()} xptoquadrado"
    antes = str((estado().get("latest_s6_trajectory") or {}).get("trajectory_id") or "")
    t0 = time.time()
    st, _, corpo = http(u + "/api/translate", {"text": texto, "speed_factor": 1.0}, prazo=60)
    tr = js(corpo) or {}
    dt = time.time() - t0
    prep = tr.get("preparation") or {}
    pv = prep.get("pre_validation") or {}
    cmd = tr.get("s6_command_envelope") or {}
    gl = (cmd.get("payload") or {}).get("glosses") or []
    fora = [w.get("original_word") for w in pv.get("word_corrections") or []] + list(pv.get("unresolved_words") or [])
    if st == 200 and g1 in gl and g2 in gl and pv.get("removed_stopwords") and any("xpto" in str(w).lower() for w in fora):
        res("V-A6P", "PASSOU", "pré-validação PT → glosas (/api/translate)",
            f"\"{texto}\" → {gl}; stopwords {pv.get('removed_stopwords')}; fora do léxico {fora}; ordem {(prep.get('grammar') or {}).get('rule')}")
    else:
        res("V-A6P", "FALHOU", "pré-validação PT → glosas (/api/translate)",
            f"HTTP {st}; glosas {gl}; stopwords {pv.get('removed_stopwords')}; fora do léxico {fora}")
    mid = cmd.get("message_id")
    achado = None
    fim = time.time() + 15
    while mid and achado is None and time.time() < fim:
        m = cons.poll(0.5)
        if m is None or m.error():
            continue
        d = js(m.value()) or {}
        if d.get("message_id") == mid:
            achado = d
    cons.close()
    if achado:
        ok, motivo = validate_message(achado, schema=CMD, profile="CMD")
        p = achado.get("payload") or {}
        if ok and achado.get("target") == "S6" and p.get("lexicon_version") == a.versao and p.get("glosses") == gl:
            res("V-A6C", "PASSOU", "comando ao S6 no Kafka (contrato CMD)", f"{mid}; producer {achado.get('producer')}; glosas {p.get('glosses')}")
        else:
            res("V-A6C", "FALHOU", "comando ao S6 no Kafka (contrato CMD)",
                f"contrato {ok} ({motivo}); target {achado.get('target')}; léxico {p.get('lexicon_version')}")
    else:
        res("V-A6C", "FALHOU", "comando ao S6 no Kafka (contrato CMD)", f"{mid or 'sem message_id'} não apareceu em {CMD} em 15 s")

    rp = tr.get("s6_reply_payload") or {}
    ref = str(rp.get("trajectory_ref") or "")
    tid = ref.rsplit("/", 1)[-1] if ref.startswith("kafka://") else ""
    if not tid:  # o translate espera até 18 s; a trajetória pode chegar depois
        fim = time.time() + 20
        while time.time() < fim and not tid:
            t = (estado().get("latest_s6_trajectory") or {})
            if t.get("trajectory_id") and str(t["trajectory_id"]) != antes:
                tid = str(t["trajectory_id"])
            time.sleep(2)
    if tid and rp.get("status") == "OK":
        res("V-A6R", "PASSOU", "tela recebe a trajetória real do S6", f"/api/translate em {dt:.1f}s: {rp.get('frame_count')} quadros, kafka://…/{tid}")
    elif tid:
        res("V-A6R", "PASSOU", "tela recebe a trajetória real do S6", f"{tid} no /api/state (o translate respondeu antes, em {dt:.1f}s: {rp.get('status')} {ref[:60]})")
    else:
        res("V-A6R", "FALHOU", "tela recebe a trajetória real do S6", f"translate {rp.get('status')} '{ref[:80]}' em {dt:.1f}s; nada novo no /api/state")
    if tid:
        ids["TRAJ"] = tid
    if mid:
        ids["CMD"] = mid

    # ---- I4 → A6 pelo Kafka, numa sessão só do teste
    sessao = "p3-verif-" + time.strftime("%Y%m%d-%H%M%S")
    prod = Producer({"bootstrap.servers": a.bootstrap, "linger.ms": 5})
    agora = datetime.now(timezone.utc)

    def sinal(g, conf, i, alts):
        ini = agora + timedelta(seconds=1.2 * i)
        return envelope(SIGN, sessao, {"sign": g, "confidence": conf, "start_at": iso(ini),
                                       "end_at": iso(ini + timedelta(seconds=1.0)), "alternatives": alts,
                                       "signer_id": "p3-verificacao"}, i)

    s1 = sinal(g1, 0.95, 0, [])
    s2 = sinal(g2, 0.40, 1, [{"sign": g3, "confidence": 0.35}])
    mk = envelope(MARK, sessao, {"marker": "NEGACAO", "confidence": 0.9, "start_at": iso(agora),
                                 "end_at": iso(agora + timedelta(seconds=2.2))}, 2)
    for t, m in ((SIGN, s1), (SIGN, s2), (MARK, mk)):
        prod.produce(t, key=sessao.encode(), value=json.dumps(m).encode())
    prod.flush(10)
    ids.update({"SINAL1": s1["message_id"], "SINAL2": s2["message_id"], "MARCADOR": mk["message_id"], "SESSAO": sessao})

    def ctx_da_sessao(e):
        return next((c for c in e.get("active_contexts") or [] if c.get("session_id") == sessao), None)

    ctx, sug = None, None
    fim = time.time() + 30
    while time.time() < fim:
        e = estado()
        ctx = ctx_da_sessao(e)
        sug = next((s for s in e.get("pending_suggestions") or [] if s.get("session_id") == sessao), None)
        if ctx and len(ctx.get("raw_glosses") or []) >= 2 and sug and "NEGACAO" in (ctx.get("facial_markers") or []):
            break
        time.sleep(1)
    rg = (ctx or {}).get("raw_glosses") or []
    if ctx and rg[:1] == [g1]:
        res("V-A6K", "PASSOU", "consome ods.i4.sign pelo Kafka", f"contexto {ctx.get('context_id')} da sessão {sessao}: {rg}")
    else:
        res("V-A6K", "FALHOU", "consome ods.i4.sign pelo Kafka", f"sessão {sessao} {'sem contexto' if not ctx else rg} em 30 s (grupo A6-libras-correcao de pé?)")
    alts = [x.get("gloss") for x in (sug or {}).get("alternatives") or []]
    if sug and sug.get("original_gloss") == g2 and g3 in alts:
        res("V-A6S", "PASSOU", "baixa confiança (< 0,75) abre sugestão", f"sugestão {sug.get('id')}: {g2} (0,40) → alternativas {alts}")
    else:
        res("V-A6S", "FALHOU", "baixa confiança (< 0,75) abre sugestão", f"pendentes da sessão: {sug}")
    fm = (ctx or {}).get("facial_markers") or []
    if "NEGACAO" in fm:
        res("V-A6F", "PASSOU", "marcador facial anexado à frase", f"facial_markers {fm}")
    else:
        res("V-A6F", "FALHOU", "marcador facial anexado à frase", f"facial_markers {fm or '-'}")

    # ---- escolha da sugestão e fechamento pelo silêncio
    cid = (ctx or {}).get("context_id")
    if sug:
        st, _, corpo = http(f"{u}/sugestoes/{sug['id']}/escolher", {"chosen_gloss": g3})
        r = js(corpo) or {}
        e = estado()
        c2 = ctx_da_sessao(e)
        fechada = next((s for s in e.get("closed_sentences") or [] if s.get("context_id") == cid), None)
        seq = (c2 or {}).get("raw_glosses") or (fechada or {}).get("raw_gloss_sequence") or []
        if st == 200 and r.get("status") == "OK" and seq == [g1, g3]:
            res("V-A6X", "PASSOU", "escolha da sugestão troca a glosa", f"POST /sugestoes/{sug['id']}/escolher: {g2} → {g3}; frase {seq}")
        else:
            res("V-A6X", "FALHOU", "escolha da sugestão troca a glosa", f"HTTP {st} {r.get('status')}; frase {seq}")
    else:
        res("V-A6X", "FALHOU", "escolha da sugestão troca a glosa", "sem sugestão para escolher (V-A6S)")

    fechada = None
    fim = time.time() + 20
    while cid and time.time() < fim and not fechada:
        time.sleep(2)
        fechada = next((s for s in estado().get("closed_sentences") or [] if s.get("context_id") == cid), None)
    if fechada:
        res("V-A6Z", "PASSOU", "frase fecha pelo silêncio (3,5 s)",
            f"{fechada.get('raw_gloss_sequence')} → ordem {fechada.get('grammatical_gloss_sequence')}; marcadores {fechada.get('facial_markers')}; {fechada.get('close_reason', '')[:50]}")
        pt = None
        fim = time.time() + a.qwen
        while time.time() < fim:
            f = next((s for s in estado().get("closed_sentences") or [] if s.get("context_id") == cid), {})
            if f.get("portuguese_sentence") or f.get("qwen_error") or f.get("qwen_status") in ("ERRO", "VAZIO"):
                pt = f
                break
            time.sleep(3)
        if pt and pt.get("portuguese_sentence"):
            res("V-A6Q", "PASSOU", "frase em português (API Qwen3)", f"\"{pt['portuguese_sentence']}\"")
        else:
            res("V-A6Q", "AVISO", "frase em português (API Qwen3)",
                f"{(pt or {}).get('qwen_status', 'sem resposta')} {(pt or {}).get('qwen_error') or ''} em {a.qwen:.0f}s (API externa)")
    else:
        res("V-A6Z", "FALHOU", "frase fecha pelo silêncio (3,5 s)", f"contexto {cid} não fechou em 20 s")
        res("V-A6Q", "AVISO", "frase em português (API Qwen3)", "sem frase fechada")

    # ---- envelope inválido: descartado (pela rota HTTP de ingestão, sem passar pelo Kafka)
    inval = envelope(SIGN, sessao + "-invalido", {"sign": g1, "confidence": 0.9}, 0)
    del inval["schema_version"]
    st, _, corpo = http(u + "/api/kafka_ingest", inval)
    r = js(corpo) or {}
    e = estado()
    entrou = any(c.get("session_id") == sessao + "-invalido" for c in e.get("active_contexts") or [])
    if st == 200 and r.get("result") is None and not entrou:
        res("V-A6D", "PASSOU", "envelope inválido é descartado", "sem schema_version: resultado nulo, nenhum contexto aberto")
    else:
        res("V-A6D", "FALHOU", "envelope inválido é descartado", f"HTTP {st}; resultado {str(r.get('result'))[:80]}; contexto aberto {entrou}")
    ids["INVALIDO"] = inval["message_id"]

    for k, v in ids.items():
        print(f"IDS {k} {v}")


if __name__ == "__main__":
    main()

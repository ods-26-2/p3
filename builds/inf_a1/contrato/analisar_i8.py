"""analisar_i8.py — confere uma sessão do I8 da inf_a1 (P3 / SIS-1).

Roda DENTRO da imagem do serviço do I8 (python 3.11 com jsonschema), com o clone do A1 em /a1. Lê as
mensagens que o inf_a1.sh tirou do Kafka com o horário de gravação no broker
("CreateTime:<ms><TAB><json>", kafka-console-consumer --property print.timestamp=true):

    python analisar_i8.py <i1.txt> <i8.txt> <session_id>

e só olha a sessão do teste (o session_id que o inf_a1.sh mandou no START ao I1).

- Contrato: cada evento do I8 passa pelo validador do CONSUMIDOR, o backend/contracts.py do próprio A1
  (carregado pelo caminho, sem importar o pacote backend inteiro).
- Latência por evento, casando o evento do I8 com a detecção do I1 pela tripla
  (session_id, frame_index, detection_id):
    kafka   = horário do evento do I8 no broker − horário da mensagem do I1 no broker (o que o I8
              acrescenta, incluindo a fila: o I8 analisa uma detecção por vez);
    captura = published_at − captured_at do próprio evento (relógio da placa nos dois; inclui o I1).
  Primeiro e último eventos dão a vazão (eventos/s) e quanto o I8 terminou depois do I1.

Imprime linhas "CHAVE valores" para o inf_a1.sh:
    I1 <mensagens> <detecções peca> <quadros com peca> <primeiro ms> <último ms>
    EVENTOS <n> <resultados> <classes de defeito>
    CONTRATO <válidas> <total> <primeiro erro>
    CONTRATOS <schema/versão vistos>
    ARTEFATO <artifact_version vistos>
    LAT_KAFKA <casados> <p50 ms> <p95 ms> <máx ms>
    LAT_CAPTURA <n> <p50 ms> <p95 ms> <máx ms>
    VAZAO <eventos/s> <atraso do último evento do I8 sobre a última mensagem do I1, ms>
"""
from collections import Counter
from datetime import datetime
import importlib.util
import json
import os
import sys


def ler(arq):
    """[(ms no broker, mensagem)] de um arquivo do kafka-console-consumer com print.timestamp."""
    saida = []
    with open(arq, encoding="utf-8", errors="replace") as f:
        for linha in f:
            linha = linha.rstrip("\n")
            if not linha.startswith("CreateTime:") or "\t" not in linha:
                continue
            ts, corpo = linha.split("\t", 1)
            try:
                saida.append((int(ts.split(":", 1)[1]), json.loads(corpo)))
            except ValueError:
                continue
    return saida


def instante(texto):
    return datetime.fromisoformat(texto.replace("Z", "+00:00")).timestamp() * 1000


def percentis(valores):
    if not valores:
        return "0 - - -"
    v = sorted(valores)

    def p(q):
        return v[min(len(v) - 1, int(round(q * (len(v) - 1))))]
    return f"{len(v)} {p(0.5):.0f} {p(0.95):.0f} {v[-1]:.0f}"


def main() -> int:
    arq_i1, arq_i8, sessao = sys.argv[1], sys.argv[2], sys.argv[3]

    i1 = [(ts, m) for ts, m in ler(arq_i1) if isinstance(m, dict) and m.get("session_id") == sessao]
    deteccoes = {}
    quadros = set()
    for ts, m in i1:
        payload = m.get("payload") or {}
        for d in payload.get("detections") or []:
            if d.get("class") == "peca":
                deteccoes[(payload.get("frame_index"), d.get("detection_id"))] = ts
                quadros.add(payload.get("frame_index"))
    ts_i1 = [ts for ts, _ in i1]
    print(f"I1 {len(i1)} {len(deteccoes)} {len(quadros)} {min(ts_i1, default=0)} {max(ts_i1, default=0)}")

    i8 = [(ts, m) for ts, m in ler(arq_i8) if isinstance(m, dict) and m.get("session_id") == sessao]
    resultados = Counter((m.get("payload") or {}).get("result", "?") for _, m in i8)
    classes = Counter((m.get("payload") or {}).get("defect_class") for _, m in i8)
    classes.pop(None, None)
    print("EVENTOS", len(i8), ",".join(f"{k}={v}" for k, v in sorted(resultados.items())) or "-",
          ",".join(f"{k}={v}" for k, v in sorted(classes.items())) or "-")

    spec = importlib.util.spec_from_file_location(
        "a1_contracts", os.path.join(os.environ.get("A1_DIR", "/a1"), "backend/contracts.py"))
    contratos = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(contratos)
    validas, primeiro, vistos, artefatos = 0, "", set(), set()
    for n, (_, m) in enumerate(i8, 1):
        vistos.add(f"{m.get('schema')}/{m.get('schema_version', '(sem)')}")
        artefatos.add(str(m.get("artifact_version")))
        try:
            contratos.validate_piece_analysis(m)
        except Exception as exc:  # noqa: BLE001 — ContractValidationError e afins
            primeiro = primeiro or f"evento {n}: {str(exc)[:160]}"
        else:
            validas += 1
    print(f"CONTRATO {validas} {len(i8)} {primeiro or '-'}")
    print(f"CONTRATOS {','.join(sorted(vistos)) or '-'}")
    print(f"ARTEFATO {','.join(sorted(artefatos)) or '-'}")

    lat_kafka, lat_captura = [], []
    for ts, m in i8:
        payload = m.get("payload") or {}
        origem = deteccoes.get((payload.get("frame_index"), payload.get("detection_id")))
        if origem is not None:
            lat_kafka.append(ts - origem)
        try:
            lat_captura.append(instante(m["published_at"]) - instante(m["captured_at"]))
        except (KeyError, TypeError, ValueError):
            pass
    print("LAT_KAFKA", percentis(lat_kafka))
    print("LAT_CAPTURA", percentis(lat_captura))
    ts_i8 = [ts for ts, _ in i8]
    if len(ts_i8) >= 2 and max(ts_i8) > min(ts_i8):
        vazao = (len(ts_i8) - 1) / ((max(ts_i8) - min(ts_i8)) / 1000)
        print(f"VAZAO {vazao:.1f} {max(ts_i8) - max(ts_i1, default=max(ts_i8)):.0f}")
    else:
        print("VAZAO - -")
    return 0


if __name__ == "__main__":
    sys.exit(main())

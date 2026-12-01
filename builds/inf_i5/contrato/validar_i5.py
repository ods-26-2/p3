#!/usr/bin/env python3
"""validar_i5.py — confere mensagens de ods.i5.transcript (P3 / SIS-1), dentro da imagem do I5.

    python3 validar_i5.py <mensagens.jsonl> <source_id esperado>

Usa o validador da própria equipe (src/kafka_publisher.py: validar_envelope_i5 — envelope EV-SINAL com
12 campos e payload ods.i5.transcript da 6c). Escreve linhas que o inf_i5.sh lê:

    CONTRATO <válidas> <total> <1º erro ou ->
    VERSOES <artifact_version distintos, separados por vírgula, ou ->
    ORIGEM <com o source_id esperado> <total>
    TEXTOS <com texto não vazio> <total> <1º texto, até 80 caracteres>
"""

import json
import sys

sys.path.insert(0, "/app")
from src.kafka_publisher import validar_envelope_i5  # noqa: E402  (código do I5, na imagem)

arquivo, origem = sys.argv[1], sys.argv[2]
total = validas = com_origem = com_texto = 0
erro = "-"
versoes: list[str] = []
primeiro_texto = ""
with open(arquivo, encoding="utf-8") as f:
    for linha in f:
        linha = linha.strip()
        if not linha:
            continue
        total += 1
        try:
            ev = json.loads(linha)
        except json.JSONDecodeError as err:
            if erro == "-":
                erro = f"JSON inválido: {err}"
            continue
        ok, motivo = validar_envelope_i5(ev, schema_esperado="ods.i5.transcript")
        if ok:
            validas += 1
        elif erro == "-":
            erro = str(motivo)
        if not isinstance(ev, dict):
            continue
        v = str(ev.get("artifact_version", ""))
        if v and v not in versoes:
            versoes.append(v)
        if ev.get("source_id") == origem:
            com_origem += 1
        texto = str((ev.get("payload") or {}).get("transcribed_text", "")).strip()
        if texto:
            com_texto += 1
            primeiro_texto = primeiro_texto or texto

print(f"CONTRATO {validas} {total} {erro}")
print(f"VERSOES {','.join(versoes) or '-'}")
print(f"ORIGEM {com_origem} {total}")
print(f"TEXTOS {com_texto} {total} {primeiro_texto[:80].replace(chr(10), ' ')}")

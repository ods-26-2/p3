#!/usr/bin/env python3
"""validar_i4.py — confere mensagens de ods.i4.sign / ods.i4.facial_marker (P3 / SIS-1), dentro da imagem do I4.

    python3 validar_i4.py <mensagens.jsonl> <schema> <session_id do teste>

Usa o validador da própria INV-2 (ods_bus/envelope.py: validate_message, perfil EV-SINAL: os seis campos fixos,
payload e captured_at/source_id/session_id/sequence/artifact_version). Escreve linhas que o inf_i4.sh lê:

    CONTRATO <válidas> <total> <1º erro ou ->
    SESSAO <com o session_id do teste> <total>
    VERSOES <artifact_version distintos ou ->
    SINAIS <sinal:confiança separados por vírgula, só da sessão do teste, ou ->
"""

import json
import sys

sys.path.insert(0, "/app")
from ods_bus.envelope import validate_message  # noqa: E402  (código do I4, na imagem)

arquivo, schema, sessao = sys.argv[1], sys.argv[2], sys.argv[3]
total = validas = da_sessao = 0
erro = "-"
versoes: list[str] = []
sinais: list[str] = []
with open(arquivo, encoding="utf-8") as f:
    for linha in f:
        linha = linha.strip()
        if not linha:
            continue
        total += 1
        try:
            msg = json.loads(linha)
        except json.JSONDecodeError as err:
            erro = erro if erro != "-" else f"JSON inválido: {err}"
            continue
        ok, motivo = validate_message(msg, schema=schema, profile="EV-SINAL")
        if ok:
            validas += 1
        elif erro == "-":
            erro = str(motivo)
        if not isinstance(msg, dict):
            continue
        v = str(msg.get("artifact_version", ""))
        if v and v not in versoes:
            versoes.append(v)
        if msg.get("session_id") == sessao:
            da_sessao += 1
            p = msg.get("payload") or {}
            rotulo = p.get("sign") or p.get("marker") or p.get("label") or "?"
            sinais.append(f"{rotulo}:{p.get('confidence', '?')}")

print(f"CONTRATO {validas} {total} {erro}")
print(f"SESSAO {da_sessao} {total}")
print(f"VERSOES {','.join(versoes) or '-'}")
print(f"SINAIS {','.join(sinais) or '-'}")

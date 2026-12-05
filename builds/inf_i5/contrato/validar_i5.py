#!/usr/bin/env python3
"""validar_i5.py — confere mensagens de ods.i5.transcript (P3 / SIS-1), dentro da imagem do I5.

    python3 validar_i5.py <mensagens.jsonl> <source_id esperado> [palavras,esperadas]

Usa o validador da própria equipe (src/kafka_publisher.py: validar_envelope_i5 — envelope EV-SINAL com
12 campos e payload ods.i5.transcript da 6c). Escreve linhas que o inf_i5.sh lê:

    CONTRATO <válidas> <total> <1º erro ou ->
    VERSOES <artifact_version distintos, separados por vírgula, ou ->
    ORIGEM <com o source_id esperado> <total>
    TEXTOS <com texto não vazio> <total> <1º texto, até 80 caracteres>
    QUALIDADE <palavras achadas> <palavras pedidas> <faltando, por vírgula, ou -> <maior nº de vezes de um
              mesmo trio de palavras> <maior sequência da mesma palavra>

QUALIDADE (05/12/2026, T-I5Q): junta os textos de todas as mensagens, na ordem. As palavras esperadas são
comparadas sem maiúsculas nem acentos. A engine FP16 pura repetia ("tô tentando aqui" × 20, "T" × 400);
o I5 266c658 corta a repetição no fim, então a falta das palavras esperadas é o sinal principal.
"""

import json
import re
import sys
import unicodedata
from collections import Counter

sys.path.insert(0, "/app")
from src.kafka_publisher import validar_envelope_i5  # noqa: E402  (código do I5, na imagem)

arquivo, origem = sys.argv[1], sys.argv[2]
palavras = [w for w in (sys.argv[3] if len(sys.argv) > 3 else "").split(",") if w.strip()]


def normalizar(texto: str) -> list[str]:
    sem_acento = unicodedata.normalize("NFD", texto.lower())
    sem_acento = "".join(c for c in sem_acento if unicodedata.category(c) != "Mn")
    return re.findall(r"\w+", sem_acento)


todos_textos: list[str] = []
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
            todos_textos.append(texto)
            primeiro_texto = primeiro_texto or texto

print(f"CONTRATO {validas} {total} {erro}")
print(f"VERSOES {','.join(versoes) or '-'}")
print(f"ORIGEM {com_origem} {total}")
print(f"TEXTOS {com_texto} {total} {primeiro_texto[:80].replace(chr(10), ' ')}")

tokens = normalizar(" ".join(todos_textos))
presentes = set(tokens)
pedidas = [normalizar(w) for w in palavras]
faltando = [w.strip() for w, n in zip(palavras, pedidas) if not n or n[0] not in presentes]
trios = Counter(zip(tokens, tokens[1:], tokens[2:]))
maior_trio = max(trios.values(), default=0)
maior_seq = seq = 0
for i, tok in enumerate(tokens):
    seq = seq + 1 if i and tok == tokens[i - 1] else 1
    maior_seq = max(maior_seq, seq)
print(f"QUALIDADE {len(palavras) - len(faltando)} {len(palavras)} {','.join(faltando) or '-'} {maior_trio} {maior_seq}")

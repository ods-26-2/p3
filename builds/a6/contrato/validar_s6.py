"""Confere a conversa A6 -> S6 de um pedido do teste (P3 / SIS-1), dentro da imagem do S6.

Uso: python validar_s6.py <comandos.jsonl> <respostas.jsonl> <message_id do comando>

Usa o validador de envelope da própria INV-2 (ods_bus.envelope.validate_message, o mesmo que o S6 aplica
ao que recebe). Imprime duas linhas que o a6.sh lê:
  COMANDO  <achado 0|1> <válido 0|1> <producer> <erro|->
  RESPOSTA <achada 0|1> <válida 0|1> <producer> <status> <trajectory_ref> <frame_count> <unknown_signs> <erro|->
"""
from __future__ import annotations

import json
import sys

from ods_bus.envelope import validate_message


def ler(caminho):
    with open(caminho, encoding="utf-8") as f:
        for linha in f:
            linha = linha.strip()
            if not linha.startswith("{"):
                continue
            try:
                yield json.loads(linha)
            except json.JSONDecodeError:
                continue


def campo(v):
    v = str(v if v not in (None, "") else "-")
    return v.replace(" ", "_")[:120]


def main():
    cmds, rpls, mid = sys.argv[1], sys.argv[2], sys.argv[3]
    cmd = next((m for m in ler(cmds) if m.get("message_id") == mid), None)
    if cmd is None:
        print("COMANDO 0 0 - comando_do_teste_não_está_no_Kafka")
    else:
        ok, erro = validate_message(cmd, profile="CMD")
        print("COMANDO 1", int(bool(ok)), campo(cmd.get("producer")), campo(erro))
    rpl = next((m for m in ler(rpls) if m.get("correlation_id") == mid), None)
    if rpl is None:
        print("RESPOSTA 0 0 - - - - - nenhuma_resposta_com_correlation_id_do_comando")
        return
    ok, erro = validate_message(rpl, profile="RPL")
    p = rpl.get("payload") or {}
    print("RESPOSTA 1", int(bool(ok)), campo(rpl.get("producer")), campo(p.get("status")),
          campo(p.get("trajectory_ref")), campo(p.get("frame_count")),
          campo(",".join(p.get("unknown_signs") or []) or "-"),
          campo(erro or (p.get("error") or {}).get("code")))


if __name__ == "__main__":
    main()

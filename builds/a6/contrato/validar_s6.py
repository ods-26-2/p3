"""Confere a conversa A6 -> S6 de um pedido do teste (P3 / SIS-1), dentro da imagem do S6.

Uso: python validar_s6.py <comandos.jsonl> <respostas.jsonl> <message_id do comando> [trajetorias.jsonl]

Usa o validador de envelope da própria INV-2 (ods_bus.envelope.validate_message, o mesmo que o S6 aplica
ao que recebe). Desde o S6 d06db83 (04/12/2026) a trajetória não vai mais para um arquivo: o S6 a publica
como evento em ods.s6.synthesis.trajectory (perfil EV-SERVICO), e a resposta traz o trajectory_id dela
(antes, trajectory_ref = s6://trajectories/<arquivo>; ainda aceito aqui). Imprime as linhas que o a6.sh lê:
  COMANDO    <achado 0|1> <válido 0|1> <producer> <erro|->
  RESPOSTA   <achada 0|1> <válida 0|1> <producer> <status> <trajectory_id> <frame_count> <unknown_signs> <erro|->
  TRAJETORIA <achada 0|1> <válida 0|1> <producer> <frame_count> <quadros> <session_id> <erro|->
"""
from __future__ import annotations

import json
import sys

from ods_bus.envelope import validate_message


def ler(caminho):
    try:
        f = open(caminho, encoding="utf-8")
    except OSError:
        return
    with f:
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
    trajs = sys.argv[4] if len(sys.argv) > 4 else None
    cmd = next((m for m in ler(cmds) if m.get("message_id") == mid), None)
    if cmd is None:
        print("COMANDO 0 0 - comando_do_teste_não_está_no_Kafka")
    else:
        ok, erro = validate_message(cmd, profile="CMD")
        print("COMANDO 1", int(bool(ok)), campo(cmd.get("producer")), campo(erro))
    rpl = next((m for m in ler(rpls) if m.get("correlation_id") == mid), None)
    if rpl is None:
        print("RESPOSTA 0 0 - - - - - nenhuma_resposta_com_correlation_id_do_comando")
        print("TRAJETORIA 0 0 - - - - sem_resposta_do_S6")
        return
    ok, erro = validate_message(rpl, profile="RPL")
    p = rpl.get("payload") or {}
    tid = p.get("trajectory_id") or p.get("trajectory_ref")
    print("RESPOSTA 1", int(bool(ok)), campo(rpl.get("producer")), campo(p.get("status")),
          campo(tid), campo(p.get("frame_count")),
          campo(",".join(p.get("unknown_signs") or []) or "-"),
          campo(erro or (p.get("error") or {}).get("code")))

    if trajs is None:
        return
    if not p.get("trajectory_id"):
        print("TRAJETORIA 0 0 - - - - a_resposta_não_traz_trajectory_id")
        return
    ev = next((m for m in ler(trajs) if (m.get("payload") or {}).get("trajectory_id") == p["trajectory_id"]), None)
    if ev is None:
        print("TRAJETORIA 0 0 - - - - nenhum_evento_com_o_trajectory_id_da_resposta")
        return
    ok, erro = validate_message(ev, schema="ods.s6.synthesis.trajectory", profile="EV-SERVICO")
    tp = ev.get("payload") or {}
    frames = tp.get("frames")
    n = len(frames) if isinstance(frames, list) else -1
    if ok and tp.get("frame_count") != n:
        ok, erro = False, f"frame_count {tp.get('frame_count')} != {n} quadros"
    if ok and tp.get("frame_count") != p.get("frame_count"):
        ok, erro = False, f"frame_count {tp.get('frame_count')} != {p.get('frame_count')} da resposta"
    print("TRAJETORIA 1", int(bool(ok)), campo(ev.get("producer")), campo(tp.get("frame_count")), n,
          campo(ev.get("session_id")), campo(erro))


if __name__ == "__main__":
    main()

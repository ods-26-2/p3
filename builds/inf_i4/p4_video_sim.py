#!/usr/bin/env python3
"""p4_video_sim.py — P4 simulado (modo arquivo) para a build inf_i4 (P3 / SIS-1). Não é código do I4 nem do P4.

O I4 (INV-2, 34d436c) lê o P4 pela memória compartilhada: shmsrc do GStreamer num socket (/tmp/p4_*_shm),
pacotes P4R1 (cabeçalho JSON + quadro BGR8 ou RG10). Para testar com um vídeo sem depender do P4 nativo da
SIS-2, este script faz o papel do P4 em modo arquivo usando a ponte da PRÓPRIA INV-2 (web_shm_publish.py:
ShmBgrPublisher e criar_cabecalho_p4r1, a mesma que o perfil "dev" do compose deles usa com a webcam):

  - cria o socket UMA vez, na partida, com o tamanho dos quadros do vídeo padrão (o shmsink fixa largura e
    altura; vídeos de outro tamanho são redimensionados), e o mantém aberto;
  - sem pedido, não manda quadros (o I4 fica esperando, como com uma câmera desligada);
  - toca cada pedido da fila (/fila/*.pedido: uma linha com o caminho do vídeo) no ritmo do vídeo, como
    uma sessão P4 nova (session_id novo, frame_id do zero): o I4 zera o segmentador a cada sessão;
  - P4SIM_LACO=sim: toca o vídeo padrão em laço, com P4SIM_PAUSA_S entre as voltas;
  - P4SIM_CAUDA_S (padrão 3): depois do último quadro do vídeo, continua a sessão com quadros PRETOS por esse
    tempo, como uma câmera que segue ligada sem ninguém na frente. O segmentador do I4 (SignSegmenter, d003f95)
    só fecha um sinal ao receber um quadro novo (mão abaixada por --end-ms, pessoa perdida por 1,5 s ou 6 s de
    sinal): sem a cauda, um vídeo curto que acaba com a mão levantada deixa o sinal aberto para sempre (visto
    na placa em 03/12/2026 com o INV2.mp4, 104 quadros). Com a pessoa perdida, o I4 corta o sinal no último
    quadro real: os pretos não entram no sinal. 0 desliga.

Escreve no log "[P4-sim] tocando <vídeo> (sessão <id>, <n> quadros, <fps> fps)" e "[P4-sim] fim de <vídeo>":
o ./inf_i4.sh testar usa as duas linhas.
"""

from __future__ import annotations

import os
import signal
import sys
import time
import uuid
from pathlib import Path

import cv2

sys.path.insert(0, "/sim")
from web_shm_publish import ShmBgrPublisher, criar_cabecalho_p4r1  # noqa: E402  (ponte P4R1 da INV-2)

SOCKET = os.getenv("P4SIM_SOCKET", "/run/ods/p4_file_shm")
VIDEO_PADRAO = os.getenv("P4SIM_VIDEO_PADRAO", "/videos/INV2.mp4")
LACO = os.getenv("P4SIM_LACO", "nao") == "sim"
PAUSA_S = float(os.getenv("P4SIM_PAUSA_S", "30"))
FILA = Path(os.getenv("P4SIM_FILA", "/fila"))
CAUDA_S = max(0.0, float(os.getenv("P4SIM_CAUDA_S", "3")))
SOURCE_ID = os.getenv("P4SIM_SOURCE_ID", "file_p3sim")
rodando = True


def parar(*_):
    global rodando
    rodando = False


signal.signal(signal.SIGTERM, parar)
signal.signal(signal.SIGINT, parar)


def tamanho(caminho: str) -> tuple[int, int]:
    cap = cv2.VideoCapture(caminho)
    ok, quadro = cap.read()
    cap.release()
    if not ok:
        raise SystemExit(f"[P4-sim] não consegui ler o vídeo padrão {caminho}")
    h, w = quadro.shape[:2]
    return w, h


def tocar(pub: ShmBgrPublisher, caminho: str) -> None:
    cap = cv2.VideoCapture(caminho)
    if not cap.isOpened():
        print(f"[P4-sim] não consegui abrir {caminho}; pedido descartado", flush=True)
        return
    fps = cap.get(cv2.CAP_PROP_FPS) or 25.0
    if not 1.0 <= fps <= 120.0:
        fps = 25.0
    total = int(cap.get(cv2.CAP_PROP_FRAME_COUNT) or 0)
    sessao = str(uuid.uuid4())
    nome = Path(caminho).name
    print(f"[P4-sim] tocando {nome} (sessão {sessao}, {total} quadros, {fps:.1f} fps, {pub.width}x{pub.height})", flush=True)
    passo = 1.0 / fps
    proximo = time.monotonic()
    n = 0

    def publicar(dados: bytes) -> None:
        nonlocal n, proximo
        cab = criar_cabecalho_p4r1(SOURCE_ID, sessao, n, pub.width, pub.height, len(dados),
                                   time.monotonic_ns(), time.clock_gettime_ns(time.CLOCK_MONOTONIC_RAW))
        pub.publish(cab, dados)
        n += 1
        proximo += passo
        espera = proximo - time.monotonic()
        if espera > 0:
            time.sleep(espera)
        elif espera < -1.0:
            proximo = time.monotonic()

    while rodando:
        ok, bgr = cap.read()
        if not ok:
            break
        if (bgr.shape[1], bgr.shape[0]) != (pub.width, pub.height):
            bgr = cv2.resize(bgr, (pub.width, pub.height), interpolation=cv2.INTER_AREA)
        publicar(bgr.tobytes())
    cap.release()
    do_video = n
    # Cauda: a "câmera" segue ligada, sem ninguém na frente (ver P4SIM_CAUDA_S no cabeçalho)
    preto = bytes(pub.width * pub.height * 3)
    for _ in range(int(round(CAUDA_S * fps))):
        if not rodando:
            break
        publicar(preto)
    print(f"[P4-sim] fim de {nome}: {n} quadros publicados ({do_video} do vídeo + {n - do_video} pretos de cauda; "
          f"sessão {sessao})", flush=True)


def proximo_pedido() -> Path | None:
    pedidos = [p for p in FILA.glob("*.pedido") if p.is_file()]
    return min(pedidos, key=lambda p: (p.stat().st_mtime, p.name)) if pedidos else None


def main() -> int:
    FILA.mkdir(parents=True, exist_ok=True)
    # Socket velho de uma execução anterior (volume desta build): o ShmBgrPublisher recusa se existir
    if os.path.lexists(SOCKET):
        os.unlink(SOCKET)
    w, h = tamanho(VIDEO_PADRAO)
    pub = ShmBgrPublisher(SOCKET, w, h)
    print(f"[P4-sim] socket {SOCKET} aberto ({w}x{h}, BGR8, P4R1); vídeo padrão {VIDEO_PADRAO}; cauda {CAUDA_S:g} s; "
          f"{'em laço' if LACO else 'toca quando pedido (fila ' + str(FILA) + ')'}", flush=True)
    try:
        while rodando:
            if LACO:
                tocar(pub, VIDEO_PADRAO)
                for _ in range(int(PAUSA_S * 2)):
                    if not rodando:
                        break
                    time.sleep(0.5)
                continue
            pedido = proximo_pedido()
            if pedido is None:
                time.sleep(0.5)
                continue
            caminho = pedido.read_text(encoding="utf-8").strip() or VIDEO_PADRAO
            pedido.unlink(missing_ok=True)
            tocar(pub, caminho)
    finally:
        pub.release()
        print("[P4-sim] encerrado", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

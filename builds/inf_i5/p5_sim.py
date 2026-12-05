#!/usr/bin/env python3
"""p5_sim.py — P5 simulado para a build inf_i5 (P3 / SIS-1). Não é código do I5 nem do P5.

Reescrito em 05/12/2026 para entregar ao I5 EXATAMENTE o que o P5 real entrega: o
produtor_shm_ring.py do repositório p5 (main ba277fd, SIS-2). O I5 não precisa de nenhum ajuste
para trocar um pelo outro. Igual ao P5 real:

  - segmento POSIX /dev/shm/jetson_audio_ring_shm, 65.544 bytes, no /dev/shm da PLACA (o compose usa
    ipc: host, como o P5 real, que roda nativo);
  - cabeçalho global '<Q' com o último frame_id escrito (0 na criação; o primeiro frame é o 1);
  - 8 posições de 8.192 bytes, posição = frame_id % 8; em cada uma: '<II' (tam_json, tam_audio) +
    JSON UTF-8 + PCM; o cabeçalho global só é atualizado depois da posição escrita;
  - áudio PCM S16LE, mono, 44.100 Hz, em blocos de 1.024 amostras (2.048 bytes, ~23,2 ms), no ritmo
    de um microfone (o I5 reamostra para 16 kHz, como faz com o P5 real);
  - metadados com as MESMAS chaves e formatos (schema, source_id, frame_id, captured_at ISO UTC com
    +00:00, timestamp_sistema_ns, payload com chunk_index, captured_at, sample_rate, channels,
    sample_format, source_id);
  - na partida, apaga e recria um segmento que já exista; ao sair, fecha e apaga (unlink).

O que muda é só a origem das amostras:
  - sem pedido, SILÊNCIO digital (zeros), como um microfone ligado numa sala quieta;
  - os arquivos (wav, ogg, flac, mp3, m4a) postos em P5_SIM_FILA (o ./inf_i5.sh falar faz isso) são
    decodificados pelo ffmpeg da imagem para 44,1 kHz mono S16LE e tocados no ritmo real; depois são
    apagados.
E o source_id padrão é P5_SIM_SOURCE_ID (p5-sim-p3, para o log dizer que é o simulado; o P5 real usa
p5-mic-usbc-01). O I5 não usa o source_id do P5 (publica com o --origem).

Convivência com o P5 real (mesmo /dev/shm): se o segmento já existe e o frame_id dele está andando,
há outro P5 vivo; o simulador espera, sem tocar no segmento, até ele parar. Pare o p5-sim antes de
rodar o P5 real (./inf_i5.sh p5-sim parar; para voltar, ./inf_i5.sh p5-sim iniciar).
"""

from __future__ import annotations

import json
import os
import signal
import struct
import subprocess
import time
from datetime import datetime, timezone
from multiprocessing import shared_memory
from pathlib import Path

# ==========================================
# 1. CONTRATO SHM (o mesmo do produtor_shm_ring.py do P5 ba277fd)
# ==========================================
SHM_NAME = "jetson_audio_ring_shm"
RING_HEADER_FORMAT = "<Q"
RING_HEADER_SIZE = struct.calcsize(RING_HEADER_FORMAT)  # 8 bytes
RING_NUM_SLOTS = 8
RING_SLOT_SIZE = 8192
SHM_TOTAL_SIZE = RING_HEADER_SIZE + (RING_NUM_SLOTS * RING_SLOT_SIZE)  # 65.544 bytes

PACKET_HEADER_FORMAT = "<II"
PACKET_HEADER_SIZE = struct.calcsize(PACKET_HEADER_FORMAT)  # 8 bytes

# ==========================================
# 2. ÁUDIO (o mesmo do P5 real)
# ==========================================
SAMPLE_FORMAT_STR = "S16LE"
CHANNELS = 1
RATE = 44100
CHUNK = 1024          # amostras por bloco: 2048 bytes em S16LE mono
BYTES_BLOCO = CHUNK * 2 * CHANNELS

SOURCE_ID = os.getenv("P5_SIM_SOURCE_ID", "p5-sim-p3").strip() or "p5-sim-p3"
FILA = Path(os.getenv("P5_SIM_FILA", "/fila"))
EXTENSOES = {".wav", ".ogg", ".flac", ".mp3", ".m4a", ".opus"}

rodando = True


def parar(*_):
    global rodando
    rodando = False


signal.signal(signal.SIGTERM, parar)
signal.signal(signal.SIGINT, parar)


def outro_p5_vivo() -> bool:
    """O segmento existe e o frame_id dele andou em 0,5 s: outro P5 (o real) está escrevendo."""
    try:
        seg = shared_memory.SharedMemory(name=SHM_NAME, create=False)
    except FileNotFoundError:
        return False
    try:
        if seg.size < RING_HEADER_SIZE:
            return False
        antes = struct.unpack_from(RING_HEADER_FORMAT, seg.buf, 0)[0]
        time.sleep(0.5)
        depois = struct.unpack_from(RING_HEADER_FORMAT, seg.buf, 0)[0]
        return depois != antes
    finally:
        seg.close()
        # Só abrimos para olhar: o resource_tracker não pode apagá-lo quando este processo sair
        try:
            from multiprocessing import resource_tracker
            resource_tracker.unregister(seg._name, "shared_memory")  # noqa: SLF001
        except Exception:  # noqa: BLE001
            pass


def criar_segmento() -> shared_memory.SharedMemory:
    # Inicializa ou limpa segmento existente em /dev/shm (como o P5 real)
    try:
        shm = shared_memory.SharedMemory(name=SHM_NAME, create=True, size=SHM_TOTAL_SIZE)
    except FileExistsError:
        old_shm = shared_memory.SharedMemory(name=SHM_NAME, create=False)
        old_shm.close()
        old_shm.unlink()
        shm = shared_memory.SharedMemory(name=SHM_NAME, create=True, size=SHM_TOTAL_SIZE)
    # Zera o ponteiro global
    shm.buf[:RING_HEADER_SIZE] = struct.pack(RING_HEADER_FORMAT, 0)
    return shm


def escrever_slot(shm: shared_memory.SharedMemory, frame_id: int, meta_dict: dict, audio_bytes: bytes) -> None:
    # Cópia do escrever_slot do produtor_shm_ring.py (P5 ba277fd)
    json_bytes = json.dumps(meta_dict, ensure_ascii=False).encode("utf-8")
    tam_json = len(json_bytes)
    tam_audio = len(audio_bytes)
    total_packet = PACKET_HEADER_SIZE + tam_json + tam_audio

    if total_packet > RING_SLOT_SIZE:
        raise ValueError(f"Pacote ({total_packet} B) excede slot ({RING_SLOT_SIZE} B)")

    slot_idx = frame_id % RING_NUM_SLOTS
    offset = RING_HEADER_SIZE + (slot_idx * RING_SLOT_SIZE)

    # Escreve cabeçalho do pacote (<II) + JSON + PCM bruto
    shm.buf[offset: offset + PACKET_HEADER_SIZE] = struct.pack(PACKET_HEADER_FORMAT, tam_json, tam_audio)
    shm.buf[offset + PACKET_HEADER_SIZE: offset + PACKET_HEADER_SIZE + tam_json] = json_bytes
    shm.buf[offset + PACKET_HEADER_SIZE + tam_json: offset + total_packet] = audio_bytes

    # Atualiza o cabeçalho global (<Q) indicando ao I5 que o frame está pronto
    shm.buf[:RING_HEADER_SIZE] = struct.pack(RING_HEADER_FORMAT, frame_id)


def carregar(caminho: Path) -> bytes:
    """Decodifica qualquer áudio para o formato do microfone do P5: S16LE mono 44,1 kHz."""
    saida = subprocess.run(
        ["ffmpeg", "-v", "error", "-nostdin", "-i", str(caminho),
         "-f", "s16le", "-acodec", "pcm_s16le", "-ac", str(CHANNELS), "-ar", str(RATE), "-"],
        capture_output=True, check=False,
    )
    if saida.returncode != 0 or not saida.stdout:
        raise RuntimeError(f"ffmpeg falhou: {saida.stderr.decode(errors='replace')[-200:]}")
    return saida.stdout


def proximo_arquivo() -> Path | None:
    candidatos = [p for p in FILA.iterdir() if p.is_file() and not p.name.startswith(".")
                  and p.suffix.lower() in EXTENSOES]
    return min(candidatos, key=lambda p: (p.stat().st_mtime, p.name)) if candidatos else None


def main() -> int:
    FILA.mkdir(parents=True, exist_ok=True)

    avisou = False
    while rodando and outro_p5_vivo():
        if not avisou:
            print(f"[P5-sim] outro P5 está escrevendo em /dev/shm/{SHM_NAME} (o P5 real?); "
                  "espero ele parar, sem tocar no segmento", flush=True)
            avisou = True
        time.sleep(5)
    if not rodando:
        return 0

    shm = criar_segmento()
    print(f"[P5-sim] publicando em '/dev/shm/{SHM_NAME}' ({SHM_TOTAL_SIZE} bytes, anel de {RING_NUM_SLOTS} x "
          f"{RING_SLOT_SIZE}); {RATE} Hz {SAMPLE_FORMAT_STR} mono, blocos de {CHUNK} amostras; "
          f"source_id {SOURCE_ID}; fila em {FILA}", flush=True)

    silencio = bytes(BYTES_BLOCO)
    frame_id = 1
    tocando: tuple[Path, bytes, int] | None = None   # (arquivo, PCM, posição em bytes)
    duracao_bloco = CHUNK / RATE
    proximo = time.monotonic()
    ultimo_olhar = 0.0
    try:
        while rodando:
            # Procura arquivo novo a cada 0,5 s, só quando não está tocando
            if tocando is None and time.monotonic() - ultimo_olhar > 0.5:
                ultimo_olhar = time.monotonic()
                arq = proximo_arquivo()
                if arq is not None:
                    try:
                        pcm = carregar(arq)
                        print(f"[P5-sim] tocando {arq.name} ({len(pcm) / (2 * RATE):.1f} s) "
                              f"a partir do frame {frame_id}", flush=True)
                        tocando = (arq, pcm, 0)
                    except Exception as err:  # noqa: BLE001 — arquivo ruim não derruba o simulador
                        print(f"[P5-sim] não consegui ler {arq.name}: {err}; descartado", flush=True)
                        arq.unlink(missing_ok=True)

            # "stream.read(CHUNK)": espera o tempo de um bloco, como o microfone
            proximo += duracao_bloco
            espera = proximo - time.monotonic()
            if espera > 0:
                time.sleep(espera)
            elif espera < -1.0:
                proximo = time.monotonic()

            if tocando is not None:
                arq, pcm, pos = tocando
                audio_raw = pcm[pos:pos + BYTES_BLOCO]
                if len(audio_raw) < BYTES_BLOCO:
                    audio_raw += bytes(BYTES_BLOCO - len(audio_raw))
                pos += BYTES_BLOCO
                if pos >= len(pcm):
                    print(f"[P5-sim] fim de {arq.name}: até o frame {frame_id}", flush=True)
                    arq.unlink(missing_ok=True)
                    tocando = None
                else:
                    tocando = (arq, pcm, pos)
            else:
                audio_raw = silencio

            # Relógio na mesma base UTC do vídeo (como o P5 real)
            now_utc = datetime.now(timezone.utc)
            ts_ns = time.time_ns()
            captured_at_iso = now_utc.isoformat()

            # Schema canônico ods.p5.audio_chunk, com as mesmas chaves do P5 real
            meta = {
                "schema": "ods.p5.audio_chunk",
                "source_id": SOURCE_ID,
                "frame_id": frame_id,
                "captured_at": captured_at_iso,
                "timestamp_sistema_ns": ts_ns,
                "payload": {
                    "chunk_index": frame_id,
                    "captured_at": captured_at_iso,
                    "sample_rate": RATE,
                    "channels": CHANNELS,
                    "sample_format": SAMPLE_FORMAT_STR,
                    "source_id": SOURCE_ID,
                },
            }

            escrever_slot(shm, frame_id, meta, audio_raw)
            frame_id += 1
    finally:
        shm.close()
        try:
            shm.unlink()
        except FileNotFoundError:
            pass
        print(f"[P5-sim] segmento removido de /dev/shm; encerrado no frame {frame_id - 1}", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

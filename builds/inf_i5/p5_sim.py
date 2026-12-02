#!/usr/bin/env python3
"""p5_sim.py — simulador do P5 (áudio) para a build inf_i5 (P3 / SIS-1). Não é código do I5 nem do P5.

O P5 da SIS-2 ainda não existe como serviço (o repositório p5 só grava 6 s em WAV; conferido em
01/12/2026). O I5 lê o P5 pela memória compartilhada POSIX /dev/shm/<P5_SHM_NAME>, no protocolo da
equipe do I5 (src/shm_audio_consumer.py): 8 bytes '<II' (tam_json, tam_audio) + JSON + PCM S16LE,
sempre sobrescrevendo o início do segmento.

Este simulador:
  - cria o segmento UMA vez e o mantém aberto (o consumidor do I5 não reconecta: um segmento recriado
    deixaria o I5 surdo);
  - manda SILÊNCIO contínuo enquanto não há o que tocar, como um microfone parado (o VAD do I5 só
    fecha um lote de fala quando chega silêncio depois dela);
  - toca, no ritmo real e em blocos de P5_SIM_CHUNK_MS, cada arquivo de áudio (wav, ogg, flac) posto
    em P5_SIM_FILA (o ./inf_i5.sh falar faz isso), reamostrado para 16 kHz mono, e o apaga depois;
  - escreve os metadados no formato do contrato ods.p5.audio_chunk do B1 (message_id, producer,
    captured_at, source_id, session_id e payload com chunk_index, sample_rate, channels,
    sample_format, duration_ms). O chunk_index cresce sem voltar a zero: o I5 descarta um bloco
    com o mesmo número do anterior.

Usa o pack_shm_packet do próprio I5 (imagem ods-i5-gpu), para o pacote ser exatamente o que ele lê.
"""

from __future__ import annotations

import datetime
import math
import os
import signal
import subprocess
import sys
import time
import uuid
from multiprocessing import shared_memory
from pathlib import Path

import numpy as np
import scipy.signal
import soundfile as sf

sys.path.insert(0, "/app")
from src.shm_audio_consumer import pack_shm_packet  # noqa: E402  (código do I5, na imagem)

TAXA = 16000
EXTENSOES = {".wav", ".ogg", ".flac"}

nome = os.getenv("P5_SHM_NAME", "jetson_audio_stream_raw").strip()
tamanho = int(os.getenv("P5_SHM_SIZE", "16384"))
bloco_ms = int(os.getenv("P5_SIM_CHUNK_MS", "20"))
source_id = os.getenv("P5_SIM_SOURCE_ID", "mic0-p3-sim")
fila = Path(os.getenv("P5_SIM_FILA", "/fila"))
amostras_bloco = TAXA * bloco_ms // 1000
sessao = str(uuid.uuid4())
rodando = True


def parar(*_):
    global rodando
    rodando = False


signal.signal(signal.SIGTERM, parar)
signal.signal(signal.SIGINT, parar)


def agora_iso() -> str:
    return datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z")


def carregar(caminho: Path) -> np.ndarray:
    try:
        dados, taxa = sf.read(str(caminho), dtype="float32", always_2d=True)
    except Exception as err:  # noqa: BLE001
        # Na Jetson (aarch64) o soundfile usa a libsndfile do Ubuntu 22.04, que não abre OGG/Opus (os
        # áudios do WhatsApp em /app/data, como o audio4.ogg: "file is malformed", 01/12/2026). O ffmpeg
        # da imagem decodifica direto para 16 kHz mono S16LE.
        print(f"[P5-sim] soundfile não leu {caminho.name} ({err}); usando o ffmpeg")
        saida = subprocess.run(
            ["ffmpeg", "-v", "error", "-nostdin", "-i", str(caminho),
             "-f", "s16le", "-acodec", "pcm_s16le", "-ac", "1", "-ar", str(TAXA), "-"],
            capture_output=True, check=False,
        )
        if saida.returncode != 0 or not saida.stdout:
            raise RuntimeError(f"ffmpeg também falhou: {saida.stderr.decode(errors='replace')[-200:]}") from err
        return np.frombuffer(saida.stdout, dtype="<i2").astype(np.float32) / 32768.0
    dados = dados.mean(axis=1)
    if taxa != TAXA:
        d = math.gcd(int(taxa), TAXA)
        dados = scipy.signal.resample_poly(dados, TAXA // d, int(taxa) // d).astype(np.float32)
    return dados


def proximo_arquivo() -> Path | None:
    candidatos = [p for p in fila.iterdir() if p.is_file() and not p.name.startswith(".")
                  and p.suffix.lower() in EXTENSOES]
    return min(candidatos, key=lambda p: (p.stat().st_mtime, p.name)) if candidatos else None


def main() -> int:
    fila.mkdir(parents=True, exist_ok=True)
    try:
        shm = shared_memory.SharedMemory(name=nome, create=True, size=tamanho)
    except FileExistsError:
        # Mesmo namespace de IPC de uma execução anterior deste container: reaproveita o segmento
        shm = shared_memory.SharedMemory(name=nome, create=False)
    print(f"[P5-sim] segmento /dev/shm/{nome} ({shm.size} bytes), blocos de {bloco_ms} ms a {TAXA} Hz, "
          f"source_id {source_id}, sessão {sessao}; fila em {fila}")

    silencio = np.zeros(amostras_bloco, dtype="<i2").tobytes()
    indice = 0
    tocando: tuple[Path, np.ndarray, int] | None = None   # (arquivo, amostras, posição)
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
                        amostras = carregar(arq)
                        print(f"[P5-sim] tocando {arq.name} ({len(amostras) / TAXA:.1f} s)")
                        tocando = (arq, amostras, 0)
                    except Exception as err:  # noqa: BLE001 — arquivo ruim não derruba o simulador
                        print(f"[P5-sim] não consegui ler {arq.name}: {err}; descartado")
                        arq.unlink(missing_ok=True)

            if tocando is not None:
                arq, amostras, pos = tocando
                parte = amostras[pos:pos + amostras_bloco]
                if len(parte) < amostras_bloco:
                    parte = np.pad(parte, (0, amostras_bloco - len(parte)))
                audio = np.clip(parte * 32767.0, -32768, 32767).astype("<i2").tobytes()
                pos += amostras_bloco
                if pos >= len(amostras):
                    print(f"[P5-sim] fim de {arq.name}: {math.ceil(len(amostras) / amostras_bloco)} blocos "
                          f"(até o bloco {indice})")
                    arq.unlink(missing_ok=True)
                    tocando = None
                else:
                    tocando = (arq, amostras, pos)
            else:
                audio = silencio

            meta = {
                "schema": "ods.p5.audio_chunk",
                "message_id": str(uuid.uuid4()),
                "producer": "P5-sim-P3",
                "captured_at": agora_iso(),
                "source_id": source_id,
                "session_id": sessao,
                "payload": {
                    "chunk_index": indice,
                    "sample_rate": TAXA,
                    "channels": 1,
                    "sample_format": "S16LE",
                    "duration_ms": bloco_ms,
                },
            }
            pacote = pack_shm_packet(meta, audio)
            shm.buf[: len(pacote)] = pacote
            indice += 1

            # Ritmo real: um bloco a cada bloco_ms, sem acumular atraso
            proximo += bloco_ms / 1000.0
            espera = proximo - time.monotonic()
            if espera > 0:
                time.sleep(espera)
            elif espera < -1.0:
                proximo = time.monotonic()
    finally:
        shm.close()
        try:
            shm.unlink()
        except FileNotFoundError:
            pass
        print(f"[P5-sim] encerrado depois de {indice} blocos")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

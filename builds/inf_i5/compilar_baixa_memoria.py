#!/usr/bin/env python3
"""compilar_baixa_memoria.py — compila um pacote MODEL com a API do P2 gastando menos memória (P3 / SIS-1).

    python3 compilar_baixa_memoria.py <pasta do pacote> [--engine-dir D] [--workspace-mb 256] [--nivel 1] [--force]

Roda na imagem ods-i5-gpu (P2 0.2.0a3 [trt], TensorRT 10.3), com runtime nvidia. Não é código do P2.

Por quê: na Jetson (01/12/2026), o p2-build do P2 0.2.0a3 não compilou o decoder do Whisper-small nem com
5,4 GB disponíveis (NvMap error 12; região de 386–773 MB para os pesos). A memória é unificada (CPU e GPU
dividem 7,4 GB), e o compile() do P2 segura o ONNX de 615 MB em bytes do Python e o reescreve
(onnx.load + SerializeToString) antes do parser, com workspace fixo de 1024 MB e otimização no nível padrão.

O que muda em relação ao p2-build (o resto é o próprio P2: read_package, validate_package, write_compiled,
manifesto, cópia do ONNX, teste com entrada zerada):
  - os eixos fixos do perfil são gravados num ONNX temporário por um SUBPROCESSO (a memória dele volta ao
    sistema antes do TensorRT começar), e o TensorRT lê esse arquivo direto (parse_from_file), sem cópia no
    Python;
  - workspace do builder em --workspace-mb (padrão 256 MB, no P2 é 1024);
  - builder_optimization_level --nivel (padrão 1; o TensorRT usa 3): menos táticas testadas, menos memória
    no build; a engine pode ficar um pouco mais lenta;
  - builder, rede e parser são liberados antes de desserializar a engine para conferir as entradas e saídas.
A pasta gerada é a mesma do p2-build (<artifact_id>-<artifact_version>, manifest.json, fp16.engine), e o
I5 a carrega pelo p2.load igual. O manifest.json registra "p2-build <versão>" (é o write_compiled do P2).
"""

from __future__ import annotations

import argparse
import gc
import json
import logging
import os
import subprocess
import sys
from collections.abc import Mapping
from datetime import datetime, timezone
from importlib.metadata import version
from pathlib import Path

import tensorrt as trt
from p2.build.compiler import BYTES_PER_MB, NETWORK_FLAGS, TrtCompiler
from p2.build.output import BuildStamp, write_compiled
from p2.build.package import OnnxIO, read_package, validate_package
from p2.errors import BuildError
from p2.manifest import Precision, ShapeProfile, resolve_engine_root

logger = logging.getLogger("p3.compilar")

# Fixa as dimensões em que min == max (o mesmo que o pin_fixed_axes do P2) e grava num arquivo novo.
# Roda num processo à parte: o onnx.load de 615 MB não fica na memória do processo que compila.
FIXAR_EIXOS = r"""
import json, sys
import onnx
origem, destino, perfis = sys.argv[1], sys.argv[2], json.loads(sys.argv[3])
modelo = onnx.load(origem)
for entrada in modelo.graph.input:
    perfil = perfis.get(entrada.name)
    if not perfil:
        continue
    dims = entrada.type.tensor_type.shape.dim
    for dim, menor, maior in zip(dims, perfil["min"], perfil["max"], strict=True):
        if menor == maior:
            dim.dim_value = menor
onnx.save(modelo, destino)
"""


class CompiladorEnxuto(TrtCompiler):
    """TrtCompiler do P2 com o compile() trocado; platform() e smoke_test() são os do P2."""

    def __init__(self, workspace_mb: int, nivel: int) -> None:
        super().__init__()
        self._workspace_mb = workspace_mb
        self._nivel = nivel

    def compile(
        self,
        onnx_path: Path,
        engine_path: Path,
        precision: Precision,
        profiles: Mapping[str, ShapeProfile],
    ) -> OnnxIO:
        fixado = self._fixar_eixos(onnx_path, engine_path.parent, profiles)
        try:
            serialized = self._construir(fixado, precision, profiles)
        except (RuntimeError, TypeError) as err:
            raise BuildError(f"TensorRT falhou ao compilar {precision}: {err}") from err
        except MemoryError as err:
            raise BuildError(f"memória insuficiente ao compilar {precision}") from err
        finally:
            if fixado != onnx_path:
                fixado.unlink(missing_ok=True)
        gc.collect()
        engine_io = self._inspect(memoryview(serialized), precision)
        engine_path.write_bytes(memoryview(serialized))
        logger.info("engine %s gravada (%.0f MB)", engine_path.name, engine_path.stat().st_size / BYTES_PER_MB)
        return engine_io

    def _fixar_eixos(self, onnx_path: Path, pasta: Path, profiles: Mapping[str, ShapeProfile]) -> Path:
        if not profiles:   # como o pin_fixed_axes do P2: sem perfil, o ONNX vai como está
            return onnx_path
        destino = pasta / f".fixado-{onnx_path.name}"
        perfis = {nome: {"min": list(p["min"]), "max": list(p["max"])} for nome, p in profiles.items()}
        logger.info("fixando os eixos do perfil num ONNX temporário (processo à parte)")
        feito = subprocess.run(
            [sys.executable, "-c", FIXAR_EIXOS, str(onnx_path), str(destino), json.dumps(perfis)],
            check=False,
        )
        if feito.returncode != 0:
            raise BuildError(f"não consegui fixar os eixos de {onnx_path.name} (código {feito.returncode})")
        return destino

    def _construir(
        self, onnx_path: Path, precision: Precision, profiles: Mapping[str, ShapeProfile]
    ) -> trt.IHostMemory:
        builder = trt.Builder(self._logger)
        network = builder.create_network(NETWORK_FLAGS)
        parser = trt.OnnxParser(network, self._logger)
        if not parser.parse_from_file(str(onnx_path)):
            erros = "; ".join(parser.get_error(i).desc() for i in range(parser.num_errors))
            self._logger.take_errors()
            raise BuildError(f"parser ONNX do TensorRT falhou: {erros}")
        config = builder.create_builder_config()
        config.set_memory_pool_limit(trt.MemoryPoolType.WORKSPACE, self._workspace_mb * BYTES_PER_MB)
        config.builder_optimization_level = self._nivel
        config.clear_flag(trt.BuilderFlag.TF32)
        if precision == "FP16":
            config.set_flag(trt.BuilderFlag.FP16)
        if profiles:
            perfil = builder.create_optimization_profile()
            for nome, limites in profiles.items():
                perfil.set_shape(nome, limites["min"], limites["opt"], limites["max"])
            config.add_optimization_profile(perfil)
        logger.info(
            "compilando %s em %s (workspace %d MB, otimização nível %d)",
            onnx_path.name, precision, self._workspace_mb, self._nivel,
        )
        serialized = builder.build_serialized_network(network, config)
        # Libera rede, parser e builder (pesos FP32 e FP16) antes de desserializar a engine para conferir
        del parser, network, config, builder
        gc.collect()
        if serialized is None:
            raise BuildError(f"compilação {precision} falhou: {self._logger.take_errors()}")
        return serialized


def main(argv: list[str] | None = None) -> int:
    logging.basicConfig(level=logging.INFO, format="%(levelname)s: %(message)s")
    ap = argparse.ArgumentParser(description="Compila um pacote MODEL com a API do P2, gastando menos memória.")
    ap.add_argument("pacote", type=Path, help="pasta do pacote com metadata.json")
    ap.add_argument("--engine-dir", type=Path, default=None, help="raiz das engines (padrão: P2_ENGINE_DIR)")
    ap.add_argument("--workspace-mb", type=int, default=256)
    ap.add_argument("--nivel", type=int, default=1, choices=range(0, 6), help="builder_optimization_level")
    ap.add_argument("--force", action="store_true", help="substitui a pasta da engine se existir")
    args = ap.parse_args(argv)

    if os.environ.get("P2_BACKEND", "") != "trt":
        logger.error("P2_BACKEND tem de ser trt (o teste da engine no fim usa o backend do P2)")
        return 1
    try:
        package = read_package(args.pacote)
        io = validate_package(package)
        gc.collect()
        destino = write_compiled(
            package,
            io,
            engine_root=resolve_engine_root(args.engine_dir, os.environ),
            force=args.force,
            stamp=BuildStamp(built_at=datetime.now(timezone.utc), tool_version=version("p2")),
            precisions=("FP16",),
            compiler=CompiladorEnxuto(args.workspace_mb, args.nivel),
        )
    except BuildError as err:
        logger.error("%s", err)
        return 1
    logger.info("pronto: %s", destino)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

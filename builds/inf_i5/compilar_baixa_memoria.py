#!/usr/bin/env python3
"""compilar_baixa_memoria.py — compila um pacote MODEL com a API do P2 gastando menos memória (P3 / SIS-1).

    python3 compilar_baixa_memoria.py <pasta do pacote> [--engine-dir D] [--workspace-mb 256] [--nivel 1]
                                      [--precisao fp16|mista] [--restricao obey|prefer] [--force]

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

--precisao mista (05/12/2026): FP16 com ilhas em FP32. Na placa, a engine FP16 do Whisper entrou em
repetição no português ("tô tentando aqui" até 448 tokens), e o mesmo código com o ONNX em FP32 (notebook,
02/12) transcreveu certo; o TensorRT avisou LayerNorm em FP16 com risco de overflow. Os ONNX do Whisper
(onnx-community/whisper-small, exportados do PyTorch 2.3) trazem a LayerNorm desmontada (ReduceMean, Sub,
Pow, ReduceMean, Add, Sqrt, Div; 25 no encoder, 37 no decoder). Ficam em FP32 (precisão da camada e tipo
da saída), o resto em FP16:
  - Reduce, Softmax e Normalization (se o parser já gerar uma);
  - Pow (elementwise) e Sqrt (unary);
  - Sub, Add e Div que recebem a saída de uma camada já marcada (x - média, variância + eps, divisão
    pelo desvio): a marcação segue a ordem das camadas (topológica) e para no Mul do gamma.
  Só camadas com saída float. --restricao obey (padrão) = OBEY_PRECISION_CONSTRAINTS: o build falha se
  não conseguir honrar; prefer = PREFER_PRECISION_CONSTRAINTS (honra quando houver implementação).
  A contagem por tipo vai ao log e a p3-precisao.json, na pasta da engine (o P2 não lista a pasta).
  O arquivo da engine continua fp16.engine e a versão termina em -fp16 (é o que o I5 pede ao P2).

Cache de arquivos (05/12/2026): na Jetson, a memória da GPU (NvMap) não toma memória do cache de
arquivos. O decoder misto falhou 3 vezes com ~5,5 GB "disponíveis", dos quais só ~2 GB livres e ~3,8 GB
em cache; o FP16 puro compilou em 02/12 logo depois de um drop_caches. Durante a compilação o próprio
ONNX (615 MB) entra no cache 3 vezes (lido no pacote, copiado para a pasta da engine, regravado com os
eixos fixos). Por isso, antes do build: grava no disco (fsync) e pede ao kernel que solte do cache
(posix_fadvise DONTNEED) esses 3 arquivos, e apaga o temporário logo depois do parser. Não pede root.
O inf_i5.sh esvazia o cache inteiro (drop_caches) antes de começar.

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
from collections import Counter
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


# Operações elementwise que herdam o FP32 da camada que as alimenta (o miolo da LayerNorm desmontada)
OPS_HERDAM_FP32 = ("SUB", "SUM", "DIV")


def marcar_fp32(network: trt.INetworkDefinition) -> Counter[str]:
    """Põe em FP32 as camadas numericamente sensíveis (ver o cabeçalho, --precisao mista). Devolve a contagem."""
    marcadas: set[str] = set()   # nomes dos tensores de saída já em FP32
    contagem: Counter[str] = Counter()
    herdam = {getattr(trt.ElementWiseOperation, nome) for nome in OPS_HERDAM_FP32}
    for i in range(network.num_layers):
        camada = network.get_layer(i)
        saidas = [camada.get_output(k) for k in range(camada.num_outputs)]
        if not saidas or any(t.dtype != trt.float32 for t in saidas):
            continue   # forma, índices, máscaras inteiras: não são contas em ponto flutuante
        tipo = camada.type
        motivo = None
        if tipo in (trt.LayerType.REDUCE, trt.LayerType.SOFTMAX, trt.LayerType.NORMALIZATION):
            motivo = tipo.name
        elif tipo == trt.LayerType.UNARY:
            camada.__class__ = trt.IUnaryLayer
            if camada.op == trt.UnaryOperation.SQRT:
                motivo = "SQRT"
        elif tipo == trt.LayerType.ELEMENTWISE:
            camada.__class__ = trt.IElementWiseLayer
            if camada.op == trt.ElementWiseOperation.POW:
                motivo = "POW"
            elif camada.op in herdam:
                entradas = (camada.get_input(k) for k in range(camada.num_inputs))
                if any(t is not None and t.name in marcadas for t in entradas):
                    motivo = camada.op.name
        if motivo is None:
            continue
        camada.precision = trt.float32
        for k, tensor in enumerate(saidas):
            camada.set_output_type(k, trt.float32)
            marcadas.add(tensor.name)
        contagem[motivo] += 1
    return contagem


def soltar_cache(*arquivos: Path) -> None:
    """Grava no disco e pede ao kernel que solte do cache de páginas (sem root). Erros só vão ao log."""
    for arq in arquivos:
        try:
            fd = os.open(arq, os.O_RDONLY)
        except OSError:
            continue
        try:
            os.fsync(fd)
            os.posix_fadvise(fd, 0, 0, os.POSIX_FADV_DONTNEED)
        except OSError as err:
            logger.warning("não consegui soltar %s do cache: %s", arq, err)
        finally:
            os.close(fd)


def memoria_mb() -> str:
    campos = {}
    with open("/proc/meminfo", encoding="ascii") as f:
        for linha in f:
            nome, valor = linha.split(":", 1)
            campos[nome] = int(valor.split()[0]) // 1024
    return f"livre {campos.get('MemFree', 0)} MB, disponível {campos.get('MemAvailable', 0)} MB, cache {campos.get('Cached', 0)} MB"


class CompiladorEnxuto(TrtCompiler):
    """TrtCompiler do P2 com o compile() trocado; platform() e smoke_test() são os do P2."""

    def __init__(self, workspace_mb: int, nivel: int, precisao: str = "fp16", restricao: str = "obey") -> None:
        super().__init__()
        self._workspace_mb = workspace_mb
        self._nivel = nivel
        self._precisao = precisao
        self._restricao = restricao
        self._contagem: Counter[str] = Counter()
        self.origens: list[Path] = []   # ONNX do pacote (main), para soltar do cache

    def compile(
        self,
        onnx_path: Path,
        engine_path: Path,
        precision: Precision,
        profiles: Mapping[str, ShapeProfile],
    ) -> OnnxIO:
        fixado = self._fixar_eixos(onnx_path, engine_path.parent, profiles)
        # Os ONNX já lidos (pacote e cópia na pasta da engine) saem do cache antes do TensorRT começar
        soltar_cache(*self.origens, onnx_path)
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
        self._registrar_precisao(engine_path.parent, precision)
        logger.info("engine %s gravada (%.0f MB)", engine_path.name, engine_path.stat().st_size / BYTES_PER_MB)
        return engine_io

    def _registrar_precisao(self, pasta: Path, precision: Precision) -> None:
        registro = {
            "ferramenta": "P3 compilar_baixa_memoria.py",
            "precisao": self._precisao,
            "precision_do_p2": precision,
            "restricao": self._restricao if self._precisao == "mista" else None,
            "camadas_fp32": dict(sorted(self._contagem.items())),
            "workspace_mb": self._workspace_mb,
            "nivel": self._nivel,
            "compilado_em": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        }
        (pasta / "p3-precisao.json").write_text(json.dumps(registro, ensure_ascii=False, indent=2) + "\n")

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
        # Pesos já no parser: o ONNX lido sai do cache e, se for o temporário, do disco
        soltar_cache(onnx_path)
        if onnx_path.name.startswith(".fixado-"):
            onnx_path.unlink(missing_ok=True)
        logger.info("memória depois do parser: %s", memoria_mb())
        config = builder.create_builder_config()
        config.set_memory_pool_limit(trt.MemoryPoolType.WORKSPACE, self._workspace_mb * BYTES_PER_MB)
        config.builder_optimization_level = self._nivel
        config.clear_flag(trt.BuilderFlag.TF32)
        if precision == "FP16":
            config.set_flag(trt.BuilderFlag.FP16)
        if precision == "FP16" and self._precisao == "mista":
            self._contagem = marcar_fp32(network)
            flag = "OBEY_PRECISION_CONSTRAINTS" if self._restricao == "obey" else "PREFER_PRECISION_CONSTRAINTS"
            config.set_flag(getattr(trt.BuilderFlag, flag))
            total = sum(self._contagem.values())
            logger.info(
                "precisão mista: %d de %d camadas em FP32 (%s), %s",
                total, network.num_layers,
                ", ".join(f"{k} {v}" for k, v in sorted(self._contagem.items())) or "nenhuma", flag,
            )
            if total == 0:
                raise BuildError("precisão mista pedida, mas nenhuma camada foi marcada em FP32 (ONNX diferente?)")
        if profiles:
            perfil = builder.create_optimization_profile()
            for nome, limites in profiles.items():
                perfil.set_shape(nome, limites["min"], limites["opt"], limites["max"])
            config.add_optimization_profile(perfil)
        logger.info(
            "compilando %s em %s (workspace %d MB, otimização nível %d)",
            onnx_path.name, precision, self._workspace_mb, self._nivel,
        )
        logger.info("memória antes do build: %s", memoria_mb())
        serialized = builder.build_serialized_network(network, config)
        # Libera rede, parser e builder (pesos FP32 e FP16) antes de desserializar a engine para conferir
        del parser, network, config, builder
        gc.collect()
        if serialized is None:
            erros = str(self._logger.take_errors())
            dica = ""
            if any(m in erros.lower() for m in ("out of memory", "allocation failed", "nvmap")):
                # 05/12/2026: o decoder misto caiu na mesma alocação de 386 MB que o FP16 puro em 01/12
                dica = (" (FALTA DE MEMÓRIA, não é a precisão: libere memória e rode de novo; "
                        "a engine que já ficou pronta não é recompilada)")
            elif self._precisao == "mista" and self._restricao == "obey":
                dica = " (precisão mista com OBEY: tente --restricao prefer, WHISPER_RESTRICAO=prefer)"
            raise BuildError(f"compilação {precision} falhou: {erros}{dica}")
        return serialized


def main(argv: list[str] | None = None) -> int:
    logging.basicConfig(level=logging.INFO, format="%(levelname)s: %(message)s")
    ap = argparse.ArgumentParser(description="Compila um pacote MODEL com a API do P2, gastando menos memória.")
    ap.add_argument("pacote", type=Path, help="pasta do pacote com metadata.json")
    ap.add_argument("--engine-dir", type=Path, default=None, help="raiz das engines (padrão: P2_ENGINE_DIR)")
    ap.add_argument("--workspace-mb", type=int, default=256)
    ap.add_argument("--nivel", type=int, default=1, choices=range(0, 6), help="builder_optimization_level")
    ap.add_argument("--precisao", choices=("fp16", "mista"), default="fp16",
                    help="mista: normalizações, Reduce, Pow, Sqrt e Softmax em FP32 (ver o cabeçalho)")
    ap.add_argument("--restricao", choices=("obey", "prefer"), default="obey",
                    help="com --precisao mista: OBEY (falha se não honrar) ou PREFER_PRECISION_CONSTRAINTS")
    ap.add_argument("--force", action="store_true", help="substitui a pasta da engine se existir")
    args = ap.parse_args(argv)

    if os.environ.get("P2_BACKEND", "") != "trt":
        logger.error("P2_BACKEND tem de ser trt (o teste da engine no fim usa o backend do P2)")
        return 1
    try:
        package = read_package(args.pacote)
        io = validate_package(package)
        gc.collect()
        compilador = CompiladorEnxuto(args.workspace_mb, args.nivel, args.precisao, args.restricao)
        compilador.origens = [package.onnx_path.resolve()]
        logger.info("memória no início: %s", memoria_mb())
        destino = write_compiled(
            package,
            io,
            engine_root=resolve_engine_root(args.engine_dir, os.environ),
            force=args.force,
            stamp=BuildStamp(built_at=datetime.now(timezone.utc), tool_version=version("p2")),
            precisions=("FP16",),
            compiler=compilador,
        )
    except BuildError as err:
        logger.error("%s", err)
        return 1
    logger.info("pronto: %s", destino)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

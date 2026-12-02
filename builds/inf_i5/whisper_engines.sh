#!/bin/sh
# whisper_engines.sh — compila e confere as engines do Whisper-small para o I5 (P3 / SIS-1).
# Roda DENTRO da imagem ods-i5-gpu (serviço whisper-engines, perfil engines), com runtime nvidia:
#   ./inf_i5.sh engines   (o inf_i5.sh confere disco e memória antes)
#
# 1. Confere cada engine (whisper-small-encoder-1.0.0, whisper-small-decoder-1.0.0): se a pasta existe e
#    carrega pelo P2 em TensorRT FP16, fica. Se existe e não carrega (corrompida, outro TensorRT), sai.
# 2. src/whisper_setup.py do I5 (= examples/whisper_setup.py do P2 fddf028): baixa os ONNX do Hugging
#    Face com sha256 conferido, poda o decoder para só "logits", empacota e compila o que falta em FP16,
#    uma etapa por processo (pula a engine já pronta). WHISPER_FORCAR=sim recompila as duas.
# 3. Libera leitura das pastas para o usuário da placa (o p2-build as cria 0700, só root; pendência do SIS-1).
# 4. Confere de novo (as duas têm de carregar, versão terminando em -fp16).
# 5. Transcreve o áudio de exemplo do P2 (jfk.wav, inglês) com o src/whisper_example.py do I5: prova a
#    cadeia encoder → decoder → tokenizer na GPU.
# 6. WHISPER_APAGAR_ONNX=sim: apaga os ONNX baixados em /modelos (a pasta da engine guarda uma cópia).
set -eu
cd /app

RAIZ=${P2_ENGINE_DIR:-/opt/ods/engines}
ENC=whisper-small-encoder-1.0.0
DEC=whisper-small-decoder-1.0.0
: "${P2_BACKEND:?P2_BACKEND tem de ser trt (sem isso o P2 cairia para a CPU)}"

conferir() {   # conferir <ref>…: 0 se todas carregam em TensorRT FP16
  python3 - "$@" <<'PY'
import sys
import p2
ok = True
for ref in sys.argv[1:]:
    try:
        h = p2.load(ref, {"precision": "FP16"})
        info = p2.info(h)
        versao = info["engine_version"] if isinstance(info, dict) else getattr(info, "engine_version", "?")
        p2.release(h)
        print(f"[P3] {ref}: carrega ({versao})")
        ok = ok and str(versao).endswith("-fp16")
    except Exception as err:  # noqa: BLE001 — qualquer falha = recompilar
        print(f"[P3] {ref}: não carrega ({type(err).__name__}: {err})")
        ok = False
sys.exit(0 if ok else 1)
PY
}

python3 -c 'import tensorrt' 2>/dev/null \
  || { echo "[P3] o módulo tensorrt não importa nesta imagem (PYTHONPATH=$PYTHONPATH)"; exit 1; }
echo "[P3] TensorRT $(python3 -c 'import tensorrt; print(tensorrt.__version__)'), P2 $(python3 -c 'import importlib.metadata as m; print(m.version("p2"))')"

FORCE=""
if [ "${WHISPER_FORCAR:-nao}" = sim ]; then
  FORCE=--force
  echo "[P3] WHISPER_FORCAR=sim: recompila as duas engines"
else
  prontas=0
  for ref in "$ENC" "$DEC"; do
    if [ -d "$RAIZ/$ref" ]; then
      if conferir "$ref"; then prontas=$((prontas + 1)); else
        echo "[P3] $ref existe e não carrega: removida para recompilar"
        rm -rf "${RAIZ:?}/$ref"
      fi
    else
      echo "[P3] $ref: ainda não existe"
    fi
  done
  if [ "$prontas" = 2 ]; then
    echo "[P3] as duas engines já estão prontas em $RAIZ; nada a compilar (WHISPER_FORCAR=sim para refazer)"
    exit 0
  fi
fi

# Download antes do whisper_setup, com novas tentativas para qualquer erro (o "--retry 5" do curl dele não
# repete queda no meio da transferência: 01/12/2026, decoder caiu em 436/586 MB). Mesmos URLs e nomes,
# lidos do próprio whisper_setup; o "-C -" retoma o arquivo parcial. O whisper_setup confere o sha256 e
# pula o que já estiver certo (se algo vier errado, ele mesmo baixa de novo e acusa o hash).
python3 - <<'PY' > /tmp/arquivos.txt
import sys
sys.path.insert(0, "src")
import whisper_setup as w
for f in w.FILES:
    print(f.url, f.name, f.sha256)
PY
confere() { [ -f "$1" ] && [ "$(sha256sum "$1" | cut -d' ' -f1)" = "$2" ]; }
while read -r url nome sha; do
  arq="/modelos/$nome"
  if confere "$arq" "$sha"; then echo "[P3] já baixado (sha256 confere): $nome"; continue; fi
  for tentativa in 1 2 3 4 5; do
    # -C - retoma o parcial; um arquivo completo daria 416 no servidor, por isso o sha256 é conferido antes
    curl -fL --http1.1 --retry 10 --retry-all-errors --retry-delay 5 -C - -o "$arq" "$url" || true
    if confere "$arq" "$sha"; then echo "[P3] baixado: $nome"; break; fi
    # Arquivo do tamanho certo e hash errado (ou maior que o esperado): recomeça do zero
    [ "$tentativa" = 3 ] && { echo "[P3] $nome ainda não confere: apagando o parcial e baixando do zero"; rm -f "$arq"; }
    [ "$tentativa" = 5 ] && { echo "[P3] não consegui baixar $nome em 5 rodadas (rede)"; exit 1; }
    echo "[P3] download de $nome incompleto; rodada $((tentativa + 1)) em 10 s (retoma do ponto)"
    sleep 10
  done
done < /tmp/arquivos.txt

inicio=$(date +%s)
if [ "${WHISPER_COMPILADOR:-p2}" = p3 ]; then
  # Compilador de pouca memória do P3 (compilar_baixa_memoria.py; ver o cabeçalho dele): os pacotes são
  # os do whisper_setup (keep_outputs e write_package dele), só a compilação muda.
  echo "[P3] preparando os pacotes com o whisper_setup do I5 (sem compilar)"
  python3 - <<'PY'
import sys
from pathlib import Path
sys.path.insert(0, "src")
import whisper_setup as w
m = Path("/modelos")
w.keep_outputs(m / w.DECODER_ONNX, m / w.DECODER_LOGITS_ONNX, w.DECODER_OUTPUTS)
w.convert_sample(m)
for nome, etapa in (("encoder", w.ENCODER), ("decoder", w.DECODER)):
    w.write_package(m / "whisper-packages" / nome, etapa, m / etapa.onnx_name)
print("[P3] pacotes prontos em /modelos/whisper-packages")
PY
  for etapa in encoder decoder; do
    ref="whisper-small-$etapa-1.0.0"
    if [ -d "$RAIZ/$ref" ] && [ -z "$FORCE" ]; then echo "[P3] $ref já pronta"; continue; fi
    echo "[P3] compilando $ref com o compilador de pouca memória do P3 (workspace ${WHISPER_WORKSPACE_MB:-256} MB, nível ${WHISPER_NIVEL:-1})"
    # shellcheck disable=SC2086
    python3 -u /p3/compilar_baixa_memoria.py "/modelos/whisper-packages/$etapa" --engine-dir "$RAIZ" \
      --workspace-mb "${WHISPER_WORKSPACE_MB:-256}" --nivel "${WHISPER_NIVEL:-1}" $FORCE
  done
  echo "[P3] compilação (P3) terminou em $(( $(date +%s) - inicio )) s"
else
  echo "[P3] compilando (whisper_setup do I5; o decoder leva vários minutos e usa muita memória)"
  # shellcheck disable=SC2086
  python3 -u src/whisper_setup.py --models-dir /modelos --engine-dir "$RAIZ" $FORCE
  echo "[P3] whisper_setup terminou em $(( $(date +%s) - inicio )) s"
fi

chmod a+rX "$RAIZ/$ENC" "$RAIZ/$DEC"
chmod -R a+rX "$RAIZ/$ENC" "$RAIZ/$DEC"

conferir "$ENC" "$DEC" || { echo "[P3] FALHOU: as engines foram gravadas, mas não carregam"; exit 1; }

if [ -f /modelos/whisper-sample.wav ]; then
  echo "[P3] transcrição de exemplo (jfk.wav do P2, em inglês):"
  if python3 -u src/whisper_example.py /modelos/whisper-sample.wav --language en; then
    echo "[P3] transcrição de exemplo: OK"
  else
    echo "[P3] transcrição de exemplo: FALHOU (as engines carregam; veja a mensagem acima)"
  fi
else
  echo "[P3] sem /modelos/whisper-sample.wav (ffmpeg não converteu o jfk.wav?): transcrição de exemplo pulada"
fi

if [ "${WHISPER_APAGAR_ONNX:-sim}" = sim ]; then
  find /modelos -mindepth 1 -delete
  echo "[P3] ONNX baixados apagados de /modelos (WHISPER_APAGAR_ONNX=sim)"
fi
du -sh "$RAIZ/$ENC" "$RAIZ/$DEC" | sed 's/^/[P3] /'
echo "[P3] PRONTO"

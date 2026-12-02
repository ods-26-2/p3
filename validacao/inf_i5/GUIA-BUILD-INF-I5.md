# Build "inf_i5": I5 contínuo (Whisper na GPU) para o A7 da nuvem

Guia de execução e de teste da build `builds/inf_i5` (P3 · SIS-1), montada em 01/12/2026. Ela faz parte da
`inf` geral: o `./ods.sh trocar inf` sobe esta build antes, como as `inf_aX`.

**Estado (02/12/2026): rodada na Jetson.** `./inf_i5.sh testar` PASSOU 7/0/0 (`validacao/inf_i5/evidencias/aceite-inf_i5-20261201-232531.txt`): `-fp16`, contrato 1/1. **Qualidade ruim:** o texto do `audio4.ogg` começa certo ("Oi gente, tô tentando aqui…") e entra em repetição até 448 tokens (20 s de Whisper para 14,7 s de áudio). Causa: a engine FP16 (no notebook, em 02/12, o mesmo código do I5 com o ONNX em FP32 transcreve o `audio4` certo e para em 36–56 tokens). O teste confere só se há texto. O `i5` falha a 1ª carga por memória e entra na 2ª (RestartCount 1). Engines compiladas com `./inf_i5.sh engines --parar-ods --pouca-memoria` (o `p2-build` não compilou o decoder: `evidencias/engines-20261201-225218-p2build-falhou.log`); `jfk.wav` transcrito certo (conf 0,90, 929 ms, 1,2 GB de GPU).

**Antes, no notebook (01/12):** O que foi validado no notebook:
- `bash -n`/`sh -n` dos scripts;
- YAML e interpolação das variáveis do compose;
- `pyflakes` do `p5_sim.py` e do `contrato/validar_i5.py`;
- simulação com o código real do I5 `aabe73b` (Python 3.10, o mesmo da imagem), descrita a seguir.

Na simulação, o `p5_sim.py` alimentou o `ShmAudioConsumer` e o `RealtimeSpeechPipeline` do I5, com um P2
falso no lugar da GPU:
- dois áudios seguidos (`audio4.ogg`, 14,4 s, e `audio9.ogg`, 6,4 s) viraram duas transcrições, sem o I5
  reconectar;
- o I5 leu 2496 dos cerca de 2500 blocos publicados;
- o `validar_i5.py` aceitou as 2 mensagens, com `source_id` e versão `-fp16`, e recusou uma mensagem
  quebrada.

Ainda não foram feitos: o `docker compose config` real, o `shellcheck`, os scripts contra um `docker`
simulado e a compilação das engines.

## 1. Para que serve

O A7 (VER-4, restaurante) roda na nuvem e consome `ods.i5.transcript`; o A6 (Libras) também usa o I5 na 6c.
Esta build deixa o I5 de pé na placa, com o Whisper-small FP16 no TensorRT pelo P2, publicando no Kafka da
nuvem (`34.66.235.91:9093`).

| Peça | Como fica | Por quê |
|---|---|---|
| **I5** (`i5`) | contínuo, GPU | `main` `aabe73b` (única branch), `Dockerfile.jetson` da equipe sem mudança |
| **P5** (`p5-sim`) | contínuo, **simulado pelo P3** | O repositório `p5` só grava 6 s em WAV (conferido em 01/12): não há serviço |
| Engines do Whisper | compiladas uma vez na placa (`./inf_i5.sh engines`) | O P2 não publica engines; o decoder deu falta de memória na placa em 05/11 |

## 2. O P5 simulado

O I5 lê o P5 pela memória compartilhada `/dev/shm/jetson_audio_stream_raw`. O pacote tem 8 bytes
`'<II'`, depois o JSON e depois o PCM S16LE, sempre no início do segmento. O `p5_sim.py` (do P3) usa o
`pack_shm_packet` do próprio I5 e escreve os metadados no contrato `ods.p5.audio_chunk` do B1.

O simulador não é o `mock_p5_shm_producer.py` da equipe, por duas razões:
- **O I5 não reconecta.** O mock cria o segmento, toca um arquivo e o apaga. O mock seguinte criaria outro
  segmento, e o I5 continuaria preso ao antigo, sem ouvir nada. O simulador cria o segmento uma vez e o
  mantém aberto.
- **O VAD só fecha uma frase quando chega silêncio depois dela.** O simulador manda silêncio contínuo,
  como um microfone parado. Sem isso, a última frase do arquivo nunca seria transcrita.

O simulador toca os arquivos (wav, ogg ou flac) que o `./inf_i5.sh falar` põe na fila, no ritmo real, e
depois os apaga. Sem pedido, não toca nada: o A7 da nuvem não recebe pedidos falsos em laço.

Quando a SIS-2 entregar o P5 nativo, ponha `I5_IPC=host` no `inf_i5.local.env` e pare o `p5-sim`.

## 3. Contornos (sem editar o código do I5)

| Contorno | Motivo | Como desfazer |
|---|---|---|
| O comando chama o `src/pipeline.py` com os argumentos do cenário 1 da equipe (`--shm --publish-kafka`, `--origem`), em vez do `run.sh` | O `scripts/1_principal_p5_kafka_p2.sh` fixa `PYTHONPATH=/app`, e o `Dockerfile.jetson` não define `P2_BACKEND`. Na base `l4t-tensorrt`, o `tensorrt` fica em `/usr/lib/python3.10/dist-packages`, fora do caminho padrão (o I1 acrescenta essa pasta). Sem ela, o P2 tenta o ONNX Runtime, e o backend ORT do P2 0.2.0a3 quebra com o `onnxruntime` 1.20.1 que o I5 fixa (`AttributeError ... NotFound`, visto no notebook). Com `P2_BACKEND=trt`, a falta de TensorRT dá erro claro | Quando a VER-4 puser `P2_BACKEND=trt` e a pasta no `PYTHONPATH` do Dockerfile e do script: voltar ao `run.sh 1` |
| `--no-save-json` | Sem isso, o I5 grava um JSON por transcrição dentro do container, sem limite | Montar um volume com rotação, se a equipe quiser os JSON |
| `I5_MODO=continuo` (padrão) | O teste precisa de transcrição de qualquer fala. O cenário 1 da equipe exige "lexie" no início (KWS por envelope de energia, heurístico) | `I5_MODO=wake-word` no `inf_i5.local.env` |

## 4. Compilar as engines (uma vez)

Na placa, use o worktree da `main`, **`/opt/ods/p3-main`** (desde 01/12/2026). O `/opt/ods/p3` está na branch
`provas`, de outra pessoa. Daqui, suba só esta build (`./inf_i5.sh`), sem `./ods.sh trocar`. Os
`.local.env`, `.secrets.env` e `resultados/` das outras builds estão em `/opt/ods/p3`, e o `trocar`
recriaria essas builds a partir do `p3-main`, sem esses arquivos.

```bash
cd /opt/ods/p3-main && git fetch && git checkout --detach origin/main   # worktree em detached HEAD
df -h /                                   # a compilação pede 8 GB livres (WHISPER_DISCO_MIN_GB)
cd builds/inf_i5
./inf_i5.sh engines                       # recusa se faltar disco ou memória e diz por quê
./inf_i5.sh engines --parar-gpu           # para só os ods-* com GPU (I1, I7) só durante a compilação
./inf_i5.sh engines --parar-ods           # para TODOS os ods-* (I's e a8_min) só durante a compilação
./inf_i5.sh engines --parar-ods --pouca-memoria   # compilador de pouca memória do P3 (ver abaixo)
```

O que o comando faz:
- Constrói a imagem `ods-i5-gpu:<I5_REF>`, se ela faltar.
- Roda o `whisper_engines.sh` na imagem. Ele chama o `src/whisper_setup.py` do I5, que é cópia idêntica
  do `examples/whisper_setup.py` do P2 `fddf028`: o script baixa os ONNX do Hugging Face com sha256
  conferido, reduz o decoder a uma única saída (`logits`) e compila encoder e decoder em FP16, uma etapa
  por processo.
- Grava `ENGINES_DIR/whisper-small-encoder-1.0.0` e `whisper-small-decoder-1.0.0`. O `p2-build` monta o
  nome da pasta como `<artifact_id>-<artifact_version>`, e o `p2.load` procura exatamente esse nome em
  `P2_ENGINE_DIR` (conferido no código do P2 em 01/12): são os nomes que o I5 pede.
- Confere que as duas carregam em TensorRT (`engine_version` terminando em `-fp16`).
- Transcreve o `jfk.wav` do P2 com o `whisper_example.py` do I5.
- Apaga os ONNX baixados (`WHISPER_APAGAR_ONNX=sim`; a pasta da engine guarda uma cópia).

Detalhes da execução:
- **Retomada:** o log fica em `resultados/engines-*.log`. Se a sessão cair, rode o comando de novo: ele
  pula a engine que já está pronta e remove a que não carrega.
- **Memória:** em 05/11/2026 o decoder deu `CUDA error 2` na placa, ainda com a versão antiga do script.
  Na placa, em 01/12, havia 2,9 GB disponíveis com tudo de pé, e parar só o I1 e o I7 (`--parar-gpu`) não
  mudou a medida: use `--parar-ods`. Se ainda faltar, o comando mostra quem ocupa a memória (`free`,
  `docker stats`, processos).
  Com os outros I's de pé sobram ~2,6 GB, e o padrão pede 4 GB (`WHISPER_RAM_MIN_MB`).
- **`--parar-gpu`:** para os containers `ods-*` que usam GPU (os desta build ficam de fora), esvazia o
  cache de páginas com `sudo` e religa os containers no fim, mesmo se a compilação falhar. Nesse
  intervalo, o A4, o A8 e o A5 da nuvem ficam sem as inferências da placa.
- **`--pouca-memoria` (02/12/2026):** o `p2-build` compilou o encoder, mas não o decoder (NvMap error 12)
  nem com 5,4 GB livres. O `compilar_baixa_memoria.py` do P3 usa a API do P2 0.2.0a3 (pacote, manifesto,
  teste da engine) e troca só o que gasta memória: fixa os eixos num processo à parte, o TensorRT lê o
  ONNX direto do arquivo, workspace de 256 MB (`WHISPER_WORKSPACE_MB`) e otimização nível 1 (`WHISPER_NIVEL`;
  engine talvez um pouco mais lenta). A pasta gerada é a mesma do `p2-build`.
- **Disco:** em 28/11 havia 4,8 GB livres, menos que os 8 GB pedidos. Antes de compilar, libere espaço:
  `docker system df`, as imagens antigas `ods-i5-cpu` e `ods-i4*` e o cache de build.
- **Imagem existente:** em 24/11 havia na placa uma build própria do usuário com o nome `ods-i5-gpu`.
  Confira com `docker images 'ods-i5*'`. Se já existir uma imagem com a tag `<I5_REF>` completa vinda de
  outra receita, use `./inf_i5.sh subir --reconstruir`.

## 5. Subir e testar

```bash
cd /opt/ods/p3-main/builds
cd inf_i5 && ./inf_i5.sh      # no p3-main, só esta build (sem ./ods.sh trocar: ver a seção 4)
./inf_i5.sh status
./inf_i5.sh falar             # toca o audio4.ogg da equipe (ou: ./inf_i5.sh falar /caminho/audio.wav)
./inf_i5.sh textos            # últimas transcrições no log
./inf_i5.sh testar            # → resultados/aceite-inf_i5-<data>.txt
```

- **Convivência:** a `inf_i5` está no conjunto das builds da nuvem (`NUVEM` do `ods.sh`). Trocar para uma
  delas, ou para a `inf`, mantém todas; trocar para uma aplicação (`a1` … `a8`) derruba todas, com aviso.
- **Na `inf`:** é base **opcional**. Se não subir (sem engines, por exemplo), o `trocar inf` avisa e segue.
  O `./inf.sh testar` toca o `INF_I5_AUDIO` e conta `ods.i5.transcript` (T-I5); sem a `inf_i5`, o T-I5 é
  AVISO. O `./inf.sh i5 [ARQUIVO]` chama o `falar` desta build.

### Resultado esperado do `testar`

| Item | Esperado | O que confere |
|---|---|---|
| T-I5C | PASSOU | `i5` e `p5-sim` em `running`, sem reinício nem erro de memória durante o teste |
| T-P5S | PASSOU | O simulador tocou o áudio até o fim (`[P5-sim] fim de …`) |
| T-I5V | PASSOU | O VAD separou fala e o Whisper respondeu (linhas `=> "…"` no log). No modo `wake-word`, lotes descartados pelo KWS viram AVISO |
| T-I5 | PASSOU | Transcrições novas em `ods.i5.transcript`, com texto |
| T-I5G | PASSOU | `artifact_version` terminando em `-fp16` (Whisper no TensorRT). `-fp32` seria ONNX Runtime na CPU |
| T-I5O | PASSOU | `source_id` = `I5_ORIGEM` (`mic_balcao_1`) |
| T-C1 | PASSOU | Contrato conferido com o `validar_envelope_i5` do próprio I5 (EV-SINAL, 12 campos), dentro da imagem dele |

O texto depende do Whisper e do áudio. O `audio4.ogg` é um exemplo da equipe, de 14,4 s a 48 kHz.

## 5.1 Próximo passo sugerido: precisão mista

**Sugestão anotada (02/12/2026), não feita:** recompilar o decoder (e, se preciso, o encoder) do Whisper em **precisão mista**. No `compilar_baixa_memoria.py`, depois do `parse_from_file`, percorrer a rede e pôr em FP32 as camadas de normalização (LayerNorm/`INormalizationLayer`), `Reduce`, `Pow` (elementwise) e `Softmax` (`layer.precision` e `set_output_type` em `trt.float32`, com `BuilderFlag.OBEY_PRECISION_CONSTRAINTS`, ou `PREFER_…` se a primeira falhar), mantendo o resto em FP16. Motivo: em FP16 o português entra em repetição até 448 tokens, e em FP32 (ONNX no notebook) o mesmo código para certo; o TensorRT avisa overflow de LayerNorm em FP16. Custos: outra janela de manutenção na placa (tela e VS Code desligados, `--parar-ods`, ~20–30 min); engine um pouco maior e mais lenta; a memória da compilação pode voltar a apertar. Alternativa: decoder inteiro em FP32 (mais garantido na qualidade, mais provável de não caber). Validar com `./inf_i5.sh testar` e conferindo o texto, não só se há texto. Também vale para o `p2-build` do SIS-1.

## 6. Pendências que esta build encontrou

| Equipe | Pendência |
|---|---|
| SIS-2 (P5) | Sem serviço: o repositório só grava 6 s em WAV. Esta build simula o P5 |
| VER-4 (I5) | O consumidor por memória compartilhada não reconecta quando o segmento é recriado. `Dockerfile.jetson` e `scripts/1_principal` sem `P2_BACKEND=trt` e sem `/usr/lib/python3.10/dist-packages` no `PYTHONPATH`. O `mock_p5_producer.py` (Kafka) importa `librosa`, que não está nos requirements, e monta um envelope diferente do contrato do B1 (`message_type`/`occurred_at` × `captured_at`/`source_id`/`session_id`); o consumidor Kafka do I5 exige o primeiro formato |
| SIS-1 (P2) | Não há engines do Whisper publicadas. O `fddf028` (decoder só com `logits`) nunca rodou na placa (T11). O backend ORT do 0.2.0a3 quebra com o `onnxruntime` 1.20.1 (`onnxruntime_pybind11_state.NotFound`). O `p2-build` cria a pasta da engine com permissão 0700 (o `whisper_engines.sh` libera a leitura depois) |

## 7. Remover

```bash
./limpar.sh                 # containers (fila mantida)
./limpar.sh --imagens       # e a imagem ods-i5-gpu:<I5_REF>
```

As engines em `ENGINES_DIR/whisper-small-*-1.0.0` **não** saem: recompilar leva muito tempo e exige
parar os outros I's. Para apagá-las, faça à mão.

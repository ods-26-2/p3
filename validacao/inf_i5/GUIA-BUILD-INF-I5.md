# Build "inf_i5": I5 contínuo (Whisper na GPU) para o A7 da nuvem

Guia de execução e de teste da build `builds/inf_i5` (P3 · SIS-1), montada em 01/12/2026. Ela faz parte da
`inf` geral: o `./ods.sh trocar inf` sobe esta build antes, como as `inf_aX`.

**05/12/2026 (tarde): I5 `1b6ae3e` (não rodado na placa).** Só Python: corta frases repetidas no decodificador (a partir de 3 tokens, na 2ª repetição) e no texto final, e aceita mais variações de "Lexie". Imagem nova `ods-i5-gpu:1b6ae3e`; engines iguais. O T-I5Q passa a ver menos repetição; o que pesa é a falta das palavras esperadas.

**05/12/2026: precisão mista no Whisper (não rodada na placa).** `./inf_i5.sh engines --parar-ods --mista` recompila encoder e decoder em FP16 com a LayerNorm e o Softmax em FP32 (seção 5.1). O teste ganhou o T-I5Q, que confere o conteúdo do texto (palavras esperadas do `audio4.ogg`) e a repetição.

**05/12/2026: I5 `266c658` e P5 simulado igual ao P5 real (não rodado na placa).** O `p5_sim.py` foi reescrito para entregar ao I5 exatamente o que o `produtor_shm_ring.py` da SIS-2 (`p5` `ba277fd`) entrega (seção 2); `i5` e `p5-sim` em `ipc: host`; o contorno de `PYTHONPATH`/`P2_BACKEND` saiu (o `Dockerfile.jetson` do `266c658` já traz os dois). Engines: mesmos nomes, as compiladas valem. Novo item no teste: T-P5F. Novo comando: `./inf_i5.sh p5-sim parar|iniciar`.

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
| **I5** (`i5`) | contínuo, GPU | `main` `1b6ae3e` (única branch, desde 05/12 à tarde; antes `266c658` e `aabe73b`), `Dockerfile.jetson` da equipe sem mudança |
| **P5** (`p5-sim`) | contínuo, **simulado pelo P3**, no mesmo formato do P5 real | O P5 real (`p5` `ba277fd`) é um script nativo com microfone USB, sem serviço; o simulado deixa a build testável sem microfone |
| Engines do Whisper | compiladas uma vez na placa (`./inf_i5.sh engines`) | O P2 não publica engines; o decoder deu falta de memória na placa em 05/11 |

## 2. O P5 simulado (igual ao P5 real)

Desde 05/12/2026, o `p5_sim.py` entrega ao I5 **o mesmo que o P5 real** (`produtor_shm_ring.py`, `p5` `ba277fd`), para trocar um pelo outro sem mudar nada no I5:

| Aspecto | P5 real e simulado (iguais) |
|---|---|
| Segmento | `/dev/shm/jetson_audio_ring_shm` **da placa** (`ipc: host` no `p5-sim` e no `i5`), 65.544 bytes |
| Layout | cabeçalho `<Q` com o último `frame_id` (0 na criação; 1º frame = 1); 8 posições de 8.192 bytes, posição = `frame_id % 8`; em cada uma `<II` (tam_json, tam_audio) + JSON + PCM; cabeçalho atualizado depois da posição |
| Áudio | PCM S16LE, mono, 44.100 Hz, blocos de 1.024 amostras (2.048 bytes, ~23,2 ms), no ritmo real; o I5 reamostra para 16 kHz |
| Metadados | `schema`, `source_id`, `frame_id`, `captured_at` (ISO UTC `+00:00`, microssegundos), `timestamp_sistema_ns`, `payload` {`chunk_index`, `captured_at`, `sample_rate`, `channels`, `sample_format`, `source_id`} |
| Ciclo de vida | na partida, apaga e recria um segmento que exista; ao sair, fecha e apaga |

Diferenças, só na origem e no rótulo:
- **Amostras:** silêncio digital sem pedido; os arquivos que o `./inf_i5.sh falar` põe na fila são decodificados pelo `ffmpeg` da imagem para 44,1 kHz mono e tocados no ritmo real. Sem pedido, o A7 da nuvem não recebe nada.
- **`source_id`:** `p5-sim-p3` (`P5_SIM_SOURCE_ID`); o real usa `p5-mic-usbc-01`. O I5 não repassa esse campo: publica com `I5_ORIGEM`.
- **Convivência:** se o segmento existe e o `frame_id` dele anda, o simulador espera sem tocar nele (outro P5 vivo).

**Conferido no notebook (05/12/2026)**, com o consumidor do próprio I5 `266c658` (`ShmAudioConsumer.from_config` com o `pipeline_config.yaml` da equipe) lendo, em separado, o `produtor_shm_ring.py` real (PyAudio falso tocando um tom de 440 Hz) e o `p5_sim.py` (o mesmo tom pela fila). Iguais nos dois: segmento de 65.544 bytes, modo `ring`, 0 saltos de `frame_id`, saída a 16 kHz, `tam_audio` 2.048, mesmas chaves e tipos, `captured_at` no mesmo formato, RMS máximo 0,088. O `tam_json` difere em 10 bytes, só pelo `source_id`. No simulado, o tom de 2,0 s apareceu de 1,3 a 3,3 s do áudio lido. Com o P5 real escrevendo, o simulador esperou; depois que o real parou, assumiu o segmento. Ao sair, o segmento foi apagado.

**Trocar pelo P5 real (microfone USB):**
```bash
./inf_i5.sh p5-sim parar          # o simulador apaga o segmento ao sair
python3 produtor_shm_ring.py      # no clone do p5, com o microfone (SIS-2)
./inf_i5.sh status                # "Segmento do P5 … (andando)" e "I5 lendo: '/dev/shm/jetson_audio_ring_shm' (modo=ring…"
# voltar: Ctrl+C no produtor e ./inf_i5.sh p5-sim iniciar
```
O I5 `266c658` reconecta sozinho quando o segmento é recriado (confere o inode). O simulado cria o segmento como root (0600); se o `p5-sim` for morto sem parar direito (kill -9) e o segmento ficar, o produtor da SIS-2, rodando como outro usuário, não consegue apagá-lo (o `/dev/shm` tem sticky bit): `sudo rm /dev/shm/jetson_audio_ring_shm` antes.

## 3. Contornos (sem editar o código do I5)

| Contorno | Motivo | Como desfazer |
|---|---|---|
| O comando chama o `src/pipeline.py` com os argumentos do cenário 1 da equipe (`--shm --publish-kafka`, `--origem`), em vez do `run.sh` | O `run.sh` é um menu interativo. Desde o `266c658` o ambiente (`P2_BACKEND=trt`, `PYTHONPATH` com o `tensorrt`, `P5_SHM_NAME`, `P5_SHM_MODE`) vem do `Dockerfile.jetson` da equipe, sem sobrescrever (o contorno de 01/12 saiu) | `run.sh 1` não serve sem terminal |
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
./inf_i5.sh engines --parar-ods --mista           # precisão mista (seção 5.1; implica --pouca-memoria)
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
| T-P5F | PASSOU | O I5 abriu `/dev/shm/jetson_audio_ring_shm` em `modo=ring` (o mesmo segmento do P5 real) |
| T-I5V | PASSOU | O VAD separou fala e o Whisper respondeu (linhas `=> "…"` no log). No modo `wake-word`, lotes descartados pelo KWS viram AVISO |
| T-I5 | PASSOU | Transcrições novas em `ods.i5.transcript`, com texto |
| T-I5Q | PASSOU | O texto traz ao menos `I5_TESTE_PALAVRAS_MIN` (3) das `I5_TESTE_PALAVRAS` (almoço, pedido, frita, reais, dieta: as do `audio4.ogg` no Whisper FP32) e não repete (nenhum trio de palavras 4 vezes, nenhuma palavra 5 vezes seguidas). Com as engines FP16 puras deve FALHAR (o I5 `266c658` corta a repetição, e sobra "Oi gente, tô tentando aqui") |
| T-I5G | PASSOU | `artifact_version` terminando em `-fp16` (Whisper no TensorRT). `-fp32` seria ONNX Runtime na CPU |
| T-I5O | PASSOU | `source_id` = `I5_ORIGEM` (`mic_balcao_1`) |
| T-C1 | PASSOU | Contrato conferido com o `validar_envelope_i5` do próprio I5 (EV-SINAL, 12 campos), dentro da imagem dele |

O texto depende do Whisper e do áudio. O `audio4.ogg` é um exemplo da equipe, de 14,4 s a 48 kHz.

## 5.1 Precisão mista (05/12/2026; não rodada na placa)

**Por quê:** na placa, a engine FP16 pura repetiu o português (`audio4.ogg`: "tô tentando aqui" até 448
tokens). No notebook (02/12), o mesmo código do I5 com o ONNX em FP32 transcreveu certo. O TensorRT avisa
LayerNorm em FP16 com risco de overflow.

**O que o P3 faz** (`compilar_baixa_memoria.py --precisao mista`, só no compilador do P3): depois do
`parse_from_file`, percorre a rede e põe em FP32 (precisão da camada e tipo da saída) as camadas de
`Reduce`, `Softmax`, `Normalization`, `Pow`, `Sqrt` e os `Sub`/`Add`/`Div` alimentados por elas. Liga
`OBEY_PRECISION_CONSTRAINTS` (`WHISPER_RESTRICAO=prefer` troca por `PREFER_…`). O resto, inclusive as
MatMul e os pesos, fica em FP16. O arquivo continua `fp16.engine`, e a versão termina em `-fp16`, que é o
que o I5 pede ao P2. A contagem vai ao log e a `p3-precisao.json`, na pasta da engine. O `./inf_i5.sh
status` e o relatório do teste mostram a precisão de cada engine (`mista`, `fp16` ou `fp16-p2`).

**Conferido no notebook (sem GPU):**
- Os ONNX do Hugging Face (sha256 do `whisper_setup`) trazem a LayerNorm desmontada (ReduceMean, Sub, Pow,
  ReduceMean, Add, Sqrt, Div).
- A mesma regra, aplicada ao grafo ONNX real, marca só as LayerNorm e os Softmax:
  - encoder: 187 nós, ou seja, 25 LayerNorm × 7 + 12 Softmax;
  - decoder: 283 nós, ou seja, 37 LayerNorm × 7 + 24 Softmax;
  - nenhum nó fora de `layer_norm`/`Softmax`.
- A marcação no TensorRT foi testada com um `tensorrt` falso: miolo da LayerNorm e Softmax em FP32; Mul do gamma, MatMul, residual e Erf em FP16; camadas inteiras de fora.
- O efeito no texto só se vê na placa.

**Na placa** (janela de manutenção: tela e VS Code desligados, ~20–30 min):

```bash
cd /opt/ods/p3-main && git fetch && git checkout --detach origin/main
cd builds/inf_i5
df -h /; free -m
./inf_i5.sh engines --parar-ods --mista   # para o i5 desta build e os ods-*; recompila o que não é misto
./inf_i5.sh testar                         # T-I5Q: o texto, não só se há texto
sudo fstrim -v /
```

- A engine atual fica no lugar até a nova ficar pronta: o P2 só troca a pasta no fim. Se a compilação
  falhar, o `i5` volta com as engines FP16.
- Se uma das duas já for mista, só a outra é recompilada.
- Se o build falhar com OBEY (sem implementação FP32 para alguma camada), repita com
  `WHISPER_RESTRICAO=prefer ./inf_i5.sh engines --parar-ods --mista`.
- Se a memória não bastar, o log mostra `NvMap`/`CUDA error 2`.
- Custos esperados: engine um pouco maior e mais lenta (conversões FP16↔FP32 em volta de cada LayerNorm).
- Se o texto continuar ruim, a alternativa é o decoder inteiro em FP32, que pede mais memória para
  compilar (não preparada).

### Resultado na placa (05/12/2026) e o que fica para depois

- O encoder misto compilou (187 camadas em FP32) e foi testado: o T-I5Q falhou (1/5 e 0/5 palavras, confiança 0,24–0,38).
- O decoder misto não compila: mesma região de 386 MB (NvMap error 12), mesmo com 5,7 GB disponíveis. O FP16 puro compilou com 5,4 GB em 02/12.
- Logs: `evidencias/engines-20261205-140232-…` e `engines-20261205-143604-…`; testes: `evidencias/aceite-inf_i5-20261205-14*.txt`.
- Parado por decisão do usuário. **Próxima tentativa: swap temporário em disco** só durante a compilação:
  - uns 3 GB, com prioridade acima do zram;
  - o `kafka` da turma pode ter páginas paradas levadas ao disco;
  - no fim: `swapoff`, apagar o arquivo e `fstrim`.
- Alternativa sem swap: ONNX com pesos em FP16 antes do parser.

**Swap temporário (`--swap`, 05/12/2026; não rodado na placa):**

```bash
./inf_i5.sh engines --parar-ods --mista --swap      # tamanho automático
./inf_i5.sh engines --parar-ods --mista --swap=2    # ou um tamanho pedido
```

- Cria `WHISPER_SWAP_ARQ` (`/var/lib/ods/swap-whisper`) com prioridade 100, acima do zram, e o liga só
  durante a compilação.
- No fim, mesmo se der erro ou houver Ctrl+C: `swapoff`, apaga o arquivo e roda `fstrim`.
- O log de compilação começa com `free -m` e `swapon --show`.
- **Tamanho automático:** o maior que deixa `MIN_LIVRE_GB` (4) livres no pico da compilação, até
  `WHISPER_SWAP_GB` (3).
- O pico é `WHISPER_PICO_GB` (2) quando os ONNX já estão em `/modelos`. Depois de uma tentativa que
  falhou, eles já estão, porque só são apagados quando a compilação termina bem.
- Com 7 GB livres sobra 1 GB para o swap; com 9 GB, os 3 GB.
- Para conferir que nada sobrou: `swapon --show` (só zram) e `ls /var/lib/ods/swap-whisper` (não existe).

**Placa 05/12 20:26, com swap de 2 GB: falhou igual.**
- Log: `evidencias/engines-20261205-202611-mista-swap-sem-memoria.log`.
- Memória antes: 5,5 GB disponíveis, mas só 2 GB livres; 3,8 GB eram cache de arquivos.
- Na Jetson, a memória da GPU (NvMap) não toma memória do cache, como já aconteceu com o I1 em 14/11.
- Em 02/12 o FP16 compilou logo depois de um `drop_caches`. O script só esvaziava o cache abaixo de
  `WHISPER_RAM_MIN_MB`.
- Desde então, o `engines` sempre esvazia o cache antes de compilar.
- O compilador também tira do cache os ONNX que ele mesmo lê e grava: `fsync` + `posix_fadvise`, sem root.
- O log mostra memória livre, disponível e em cache no início, depois do parser e antes do build.
- O swap fica como opção, sem prova de ajuda.

**Placa 05/12 20:41: decoder misto compilado.**
- Log: `evidencias/engines-20261205-204059-mista-decoder-compilado.log`.
- Com o cache esvaziado antes, havia 6,5 GB livres.
- Dentro do container, a conferência de sha256 dos ONNX encheu o cache de novo, até 3 GB. Mesmo assim, o
  build passou com 2 GB livres e 4,3 GB disponíveis.
- 166 s de compilação; engine de 372 MB.
- As duas engines estão em precisão mista.
- `jfk.wav`: texto certo, confiança 0,912 (o FP16 dava 0,903), 804 ms, 830 MB de GPU (o FP16 usava 1,2 GB).
- Não dá para separar qual das duas mudanças decidiu: o `drop_caches` ou o `fadvise`.

## 6. Pendências que esta build encontrou

| Equipe | Pendência |
|---|---|
| SIS-2 (P5) | (05/12, `ba277fd`) produtor nativo com microfone USB, sem serviço nem Dockerfile, sem `message_id`/`producer`/`session_id`/`duration_ms` do B1. Esta build simula o P5 no mesmo formato |
| VER-4 (I5) | (resolvidos no `266c658`: reconexão, `P2_BACKEND`/`PYTHONPATH`, `resource_tracker`) O `mock_p5_producer.py` (Kafka) importa `librosa`, que não está nos requirements, e monta um envelope diferente do contrato do B1 (`message_type`/`occurred_at` × `captured_at`/`source_id`/`session_id`); o consumidor Kafka do I5 exige o primeiro formato |
| SIS-1 (P2) | Não há engines do Whisper publicadas. O `fddf028` (decoder só com `logits`) nunca rodou na placa (T11). O backend ORT do 0.2.0a3 quebra com o `onnxruntime` 1.20.1 (`onnxruntime_pybind11_state.NotFound`). O `p2-build` cria a pasta da engine com permissão 0700 (o `whisper_engines.sh` libera a leitura depois) |

## 7. Remover

```bash
./limpar.sh                 # containers (fila mantida)
./limpar.sh --imagens       # e a imagem ods-i5-gpu:<I5_REF>
```

As engines em `ENGINES_DIR/whisper-small-*-1.0.0` **não** saem: recompilar leva muito tempo e exige
parar os outros I's. Para apagá-las, faça à mão.

# Build "inf_a1": I8 contínuo (modelo real) para o A1 da nuvem

Guia de execução e de teste da build `builds/inf_a1` (P3 · SIS-1). A build foi montada em 27/11/2026 e
refeita em 03/12/2026 para o I8 da sprint 4 (`main` `02f41dc`), que tem modelo treinado.

**Estado (03/12/2026):** a versão nova ainda não rodou na Jetson. Validações feitas só no notebook:
- `bash -n` dos scripts; YAML e interpolação do compose com o `inf_a1.env`; `pyflakes` do `analisar_i8.py`;
- eventos `ods.i8.piece_analysis` 1.0 e `ods.industria.defeito_classificado` 2.0 montados pelo próprio
  builder do I8 (4 resultados × 2 versões) passaram no validador do **A1** `main` `276cd43`
  (`backend/contracts.py`);
- o `analisar_i8.py` rodou contra mensagens simuladas (outra sessão misturada, classe `ball` misturada,
  linhas sem JSON): 160 de 160 eventos válidos no validador do A1, latência casada por detecção;
- testes do I8 sem Torch (`tests/test_service.py`, `tests/test_kafka_publisher.py`): 37 passaram e 1 foi
  pulado (Python 3.10 no notebook).

**Ainda falta:** o `docker compose config` real (o notebook não tem o plugin), o `shellcheck` (não
instalado), a imagem `Dockerfile.servico` construída na placa e uma execução com o I1.

## 1. Para que serve

O A1 (VER-1, na GCP com o Kafka da nuvem) consome `ods.i8.piece_analysis` (contrato 1.0 da B1, tópico da
6c) e `ods.industria.defeito_classificado` (2.0). Esta build deixa de pé o **serviço contínuo do I8**
(`i8-serve`, `Dockerfile.servico` da VER-1 copiado no compose com uma linha a mais: `pip==26.3` no venv,
contorno de 04/12/2026 porque o pip 23.0.1 do Debian bookworm não instala o Torch do índice do PyTorch). O ciclo para cada detecção:
1. lê as detecções da classe `peca` em `ods.i1.detections`;
2. recorta a caixa no quadro do vídeo;
3. roda o modelo da sprint 4, que classifica caixas de papelão (ResNet18 em CPU + regressão logística de
   conformidade + classificador de defeitos + política);
4. publica um evento por detecção em **`ods.i8.piece_analysis`**.

Por que esse tópico: não exige mudança de código de nenhum grupo, porque o A1 `main` já consome os dois
(conferido no notebook). Os eventos de exemplo sintéticos (4 por minuto, ~5,7 mil por dia no A1) **saíram
em 03/12/2026** (decisão do usuário).

**Quadros:** o I8 roda no **modo arquivo** (`I8_VIDEO`), sem P4:
- o vídeo é o `dataset/real/VER1/VER1.mp4` do repositório do I8 (o do treino: 1280x720, 24 fps, 10 s,
  7 caixas);
- ele é **diferente** do `assets/VER1.mp4` do P3 (4K);
- o `inf_a1.sh` o copia, no commit fixado, para `VIDEO_DIR/VER1-i8.mp4`;
- o I1 da `inf_a4` é pedido com esse mesmo arquivo;
- o I8 lê o N-ésimo quadro dele, pela mesma numeração que o I1 usa (conferido no código dos dois).

O filtro `I8_SOURCE_ID=VER1-esteira` impede o I8 de recortar detecções feitas sobre outro vídeo. O modo
SHM do P4 (`ipc: host` e o `/tmp` da placa) não é usado.

**Consequência:** o A1 só recebe eventos quando alguém pede uma sessão ao I1: `./inf_a1.sh i1` ou
`./inf_a1.sh testar`. Fora disso, o I8 fica parado, esperando.

## 2. As inferências que o A1 usa

| Inferência | Como fica | Por quê |
|---|---|---|
| **I8 peças** | **contínuo** (`i8`, imagem `ods-i8-servico:<I8_REF>`) | É a que o A1 consome |
| I1 detecção (VER1, `app-industry`, classe `peca`) | sob demanda, pelo I1 da `inf_a4`: `./inf_a1.sh i1 [QUADROS]` (padrão 240, o vídeo inteiro), com `"source": "/videos-p3/VER1-i8.mp4"`, `"source_id": "VER1-esteira"` e `session_id` novo | O I8 depende das caixas do I1; o orquestrador atende um modelo por vez |
| P7 pan-tilt | fora | O A1 comanda o P7, mas a SIS-2 não tem Kafka para ele |

## 3. Subir e testar

```bash
cd /opt/ods/p3-main && git fetch && git checkout --detach origin/main
cd builds/inf_a1
df -h /
./inf_a1.sh                  # constrói ods-i8-servico (Debian + Torch CPU + ResNet18), sobe, copia o vídeo
docker builder prune -af ; df -h /
./inf_a1.sh testar           # → resultados/aceite-inf_a1-<data>.txt (+ pasta com mensagens, logs, benchmark)
./inf_a1.sh latencia         # só o benchmark do I8 na placa
```

Pré-requisitos e cuidados:
- **A `inf_a4` precisa estar de pé** (I1), no mesmo Kafka.
- **Imagem nova** (a primeira construção baixa o `debian:bookworm-slim`, o Torch CPU e os pesos da
  ResNet18): confira o disco antes e depois.
- **Imagem antiga:** a `ods-i8-publisher:051851f…` deixou de ser desta build. Ela só serve à build `a1`,
  parada; pode sair com `docker rmi` se ninguém for usar.
- **`A1_REF` mudou para `276cd43`:** o clone `SRC_DIR/a1` é o mesmo da `inf` e do `a1`. A taxonomia é
  idêntica à do `5d17305`.

### Resultado esperado do `testar`

| Item | Esperado | O que confere |
|---|---|---|
| T-I8C | PASSOU | `i8` `running`, sem reinício no teste, log `servico_iniciado` com `composition-sprint4-001` |
| T-I1 | PASSOU? | Detecções `peca` do I1 na sessão do teste. **Risco:** o `app-industry` do I1 nunca foi testado neste vídeo (doc. da VER-1). Sem `peca`, FALHOU: recado à MOD-1/VER-1 |
| T-I8 | PASSOU | Eventos do I8 em `ods.i8.piece_analysis` com o `session_id` do teste; o log mostra publicados e descartados |
| T-C1 | PASSOU | Contrato pelo validador do **consumidor** (`backend/contracts.py` do A1 `276cd43`), dentro da imagem do I8 |
| T-I8R | PASSOU ou AVISO | Há `CONFORMING` e `NON_CONFORMING` (gabarito da VER-1: 3 caixas íntegras, 4 `FURADO_AMASSADO`). Só AVISO: a política é provisória e o teste não casa detecção com caixa |
| T-I8L | PASSOU (medida) | **Latência na placa**, de dois jeitos:<br>• I1 → I8 pelo broker: horário do evento do I8 − horário da mensagem do I1, casados por `frame_index` + `detection_id`; p50, p95 e máximo;<br>• `published_at` − `captured_at` do próprio evento;<br>• vazão do I8 (eventos/s) e quanto ele terminou depois do I1. |
| T-I8B | PASSOU (medida) | Benchmark da própria VER-1 (`scripts/benchmark.py`) na imagem: `I8_BENCH_REPETICOES` (30) repetições sobre um recorte de caixa (`T4_f150.jpg`). Dá o tempo por peça (p50/p95) e a extração. No notebook da VER-1: média de 33,8 ms |

**Como ler a latência:** o I8 analisa uma detecção por vez. Se o I1 publicar mais rápido do que o I8
analisa, a latência I1 → I8 cresce ao longo da sessão, por causa da fila. O tempo de processamento por
peça é o do T-I8B. Para aliviar a CPU: `I8_FRAME_STRIDE=2` no `inf_a1.local.env`.

## 4. Guardar no notebook e subir de lá

```bash
cd ~/Documents/GitHub/p3/builds/inf_a1
./guardar-no-notebook.sh          # ~/ods-imagens/inf_a1-AAAAMMDD-HHMM/ (imagem ods-i8-servico)
./subir-do-notebook.sh [pasta]
```

## 5. Remover

```bash
./limpar.sh                         # containers
./limpar.sh --imagens               # também a imagem ods-i8-servico:<I8_REF>
rm /var/lib/ods/videos/VER1-i8.mp4  # o vídeo copiado (o limpar não apaga vídeos)
```

## 6. Pontos em aberto (VER-1)

- `I8_ARTIFACT_VERSION` é obrigatório, e o README do I8 não diz o valor da sprint 4: o P3 usa
  `composition-sprint4-001`. Confirmar.
- O README do I8 ainda mostra os artefatos `*-csv-001` no exemplo de compose. A build usa os
  `*-sprint4-001`, como a VER-1 pediu.
- Os rótulos do conjunto aguardam revisão humana; a política é provisória (sem `ANOMALY` rotulada); a
  licença das imagens está "a confirmar".

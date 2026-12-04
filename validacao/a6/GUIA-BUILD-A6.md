# Guia — build `a6`: cadeia do A6 (Libras) inteira na Jetson

**Manual de operação** (subir, rodar o vídeo, testar): [`builds/a6/MANUAL.md`](../../builds/a6/MANUAL.md).

Build refeita em 03/12/2026 (decisão do usuário): tudo na placa, no **Kafka da turma da placa**
(`172.18.4.56:9093`), com o vídeo `INV2.mp4` da pasta da SIS-2.

```
p4-sim ──INV2.mp4 (memória compartilhada P4R1)──> i4 ──ods.i4.sign / ods.i4.facial_marker──> a6
   (build inf_i4)                                (inf_i4)                                    │  ▲
                                                           ods.s6.synthesis.command ─────────┘  │
                                                   s6 ──── ods.s6.synthesis.reply ──────────────┘
                                                (build a6)
```

| Componente | Repositório e commit | Onde | Observação |
|---|---|---|---|
| A6 (APL-2) | `a6` `main` `534db9c` (04/12; antes `bc08735`, `f9bd2d8`) | `builds/a6` | Dockerfile da equipe, `--no-mock`, porta 8086 |
| S6 (INV-2) | `s6` `main` `6cac9d6` (03/12) | `builds/a6` | Dockerfile da equipe; grupo `S6-synthesis-jetson` |
| I4 (INV-2) | `i4` `main` `d003f95` (03/12) | `builds/inf_i4` | imagem do P3 (`pyarrow==17.0.0`), modelo geral, `--expr-rules padrao` |
| P4 | simulado pelo P3 | `builds/inf_i4` | `p4_video_sim.py`, toca o `INV2.mp4` quando pedido |

Fora, pelo código: o A6 não consome I5, P5 nem S4 (a 6c os lista).

## Passos na placa

Rodar do worktree **`/opt/ods/p3-main`**, só com os scripts da build (sem `./ods.sh trocar`).

1. **Remover a `a8_min`, antes de atualizar o clone** (o `limpar.sh` dela sai do Git nesta atualização):

   ```bash
   cd /opt/ods/p3-main/builds/a8_min
   ./limpar.sh --imagens          # containers + imagens ods-a8-backend/frontend:c2fe14c + cache de build
   # opcional: ./limpar.sh --dados (apaga o banco MySQL de teste; pede para digitar "a8_min")
   ```

   A `inf_a8` (I7) não é tocada. A pasta `builds/a8_min` fica com os arquivos fora do Git
   (`a8_min.secrets.env`, `resultados/`): depois da atualização, `rm -rf /opt/ods/p3-main/builds/a8_min`
   (as evidências já estão em `validacao/a8_min/evidencias/`).

2. **Atualizar o clone e conferir a placa:**

   ```bash
   cd /opt/ods/p3-main && git fetch && git checkout --detach origin/main
   df -h /                         # a imagem do I4 (torch + MediaPipe) tem alguns GB: >= 8 GB livres
   free -m
   docker ps --filter name='^kafka$' --format '{{.Status}}'
   ```

3. **Subir** (sobe a `inf_i4` antes, se ela não estiver de pé; constrói o I4, o S6 e o A6 na 1ª vez):

   ```bash
   cd /opt/ods/p3-main/builds/a6 && ./a6.sh
   sudo fstrim -v /                # depois de construir imagens grandes (lição de 02/12)
   docker builder prune -af
   ```

   Esperado no fim: `S6 ouvindo ods.s6.synthesis.command`, `tradutor do A6: http://172.18.4.56:8086`,
   `A6 conectado ao Kafka 172.18.4.56:9093`.

4. **Testar:**

   ```bash
   ./a6.sh testar                  # → resultados/aceite-a6-<data>.txt (copiar para validacao/a6/evidencias/)
   ```

5. **Usar:** abrir `http://172.18.4.56:8086`; `./a6.sh tocar` toca o `INV2.mp4` (os sinais aparecem
   na tela e no log); `./a6.sh traduzir "o aluno foi ao banco"` pede uma síntese ao S6.

6. **Testes das equipes** (`./a6.sh repos [s6|a6|i4]` → `resultados/repos-a6-<data>.txt`; o pytest é instalado
   no `/tmp` de cada container, então a placa precisa de internet):

   | Item | O que roda | Esperado hoje |
   |---|---|---|
   | R-S6 | testes unitários do S6: os `tests/test_s6_*.py` do repositório **`i4`** (o `s6` não tem testes), contra o clone do `s6` montado como pacote, na imagem `ods-s6` | **10 passam, 1 falha**: `test_synthesize_single_sign_has_no_transition_segments` (o teste importa `s6.schema…` e o S6 importa `schema…`: a mesma classe carregada duas vezes, e o `isinstance` falha; não é defeito da síntese). Rodado no notebook em 03/12 |
   | R-A6 | `testar_com_s6.py` da APL-2 (integração: comando ao S6 real pelo Kafka e espera a resposta), na imagem `ods-a6`, com o S6 de pé; depois o P3 confere no Kafka se o S6 respondeu ao `correlation_id` do script | PASSOU, ou **AVISO** quando o script perde a resposta que o S6 deu (placa, 03/12: perdeu; ele assina com `latest` e um `poll` de 1 s antes de mandar o comando). FALHOU só se o S6 não respondeu. O script sai sempre com 0: o resultado vem da saída |
   | R-I4 | `../inf_i4/inf_i4.sh repos` (suíte `tests/` da INV-2, sem os `test_s6_*`) | todos passando (eram 74/77 em 24/11, antes do `pyarrow` fixado; placa 03/12: 66 passed) |

   **I5 fora (usuário, 03/12):** o A6 não consome o I5 (só a 6c o lista). Ele entrou no `repos` como R-I5 e rodou
   uma vez na placa (28 passaram, 2 falharam pelo `librosa` ausente, 4 erros porque a imagem Jetson não abre o
   `.ogg` Opus dos testes do VAD: [`evidencias/repos-a6-20261203-201220.txt`](evidencias/repos-a6-20261203-201220.txt));
   saiu do `a6.sh` em seguida. A suíte do I5 é assunto da build `inf_i5`.

   O A6 não tem testes unitários (o `testes/teste.py` abre a webcam; o `testar_todos_exemplos.py` precisa
   dos exemplos do I4 e só gera relatórios).

## Resultado esperado do `./a6.sh testar`

| Item | Esperado | O que confere |
|---|---|---|
| T-A6C | PASSOU | A6 e S6 de pé, sem reinício durante o teste |
| T-A6W | PASSOU | página do tradutor (HTTP 200) e léxico carregado (o `kafka_connected` do A6 não serve: fica `true` mesmo sem broker) |
| T-GRP | PASSOU | grupos `A6-libras-correcao` e `S6-synthesis-jetson` com consumidor no broker |
| T-A6S | PASSOU | o pedido de tradução gerou um `ods.s6.synthesis.command` do A6, válido pelo validador da INV-2 |
| T-S6 | PASSOU | o S6 real respondeu com `correlation_id` do comando, `status OK`, envelope válido |
| T-A6R | PASSOU | o A6 consumiu a resposta do S6 real (aparece no log) |
| **T-A6M** | **AVISO** | **a tela usa a trajetória do S6 simulado do A6, não a do S6 real** (defeito do A6, abaixo) |
| T-P4S | PASSOU | o P4 simulado tocou o `INV2.mp4` até o fim (104 quadros + 90 pretos de cauda) |
| T-I4 | PASSOU | o I4 publicou `ods.i4.sign` durante o vídeo |
| T-A6I | PASSOU | o A6 recebeu os sinais (`I4 -> A6` no log) |
| T-A6D | PASSOU | o A6 não descartou nenhuma mensagem |
| T-QW | PASSOU ou AVISO | frase em português pela API Qwen3 (precisa de internet na placa) |

O texto dos sinais não é conferido: a INV-2 diz que o modelo geral acerta pouco ao vivo.

## Trajetórias do S6 no A6 e nomes dos containers (A6 `534db9c`, 04/12/2026; ainda não rodado na placa)

O A6 `534db9c` copia a trajetória de cada `ods.s6.synthesis.reply` para `/app/avatar/entry/` (`buscar_trajetoria`,
em `avatar/servico_avatar.py`). Ordem: pasta `S6_TRAJECTORY_DIR` → HTTP (`S6_TRAJECTORY_BASE_URL`) →
`docker cp S6_CONTAINER:<pasta>/<arquivo>`. Se nada der certo, **gera uma trajetória simulada no lugar, sem erro**.

- **Nomes fixos:** `A6_CONTAINER=ods-a6` e `S6_CONTAINER=ods-s6` no `a6.env` (`container_name` no compose). O `.env`
  da APL-2 traz o nome da **imagem** (`ods-s6:<commit>`), que o `docker cp` não aceita; o código tenta antes o que vem
  antes do `:`, que agora é o nome do container.
- **O `docker cp` de dentro do A6 não roda:** a imagem não tem o cliente `docker`, e montar o socket do Docker daria
  ao servidor web (porta 8086) o controle da placa. Em vez disso, o volume `s6-trajetorias` também é montado no A6
  (só leitura, `/data/trajectories`) com `S6_TRAJECTORY_DIR=/data/trajectories`: o passo 1 acha o arquivo real.
- **Cópia em dois passos pela placa** (o fluxo com os nomes dos containers), para repor uma trajetória que o A6
  trocou pela simulada:

  ```bash
  ./a6.sh trajetoria                    # a última que o S6 gravou
  ./a6.sh trajetoria s6://trajectories/<arquivo>.json
  # = docker cp ods-s6:/data/trajectories/<arquivo> <temp>
  #   docker cp <temp>/<arquivo> ods-a6:/app/avatar/entry/<arquivo>
  ```

- **Teste:** o **T-A6T** confere se `/app/avatar/entry/<arquivo>` no A6 é igual ao do S6 (PASSOU), se é a simulada
  (FALHOU, DIFERENTE) ou se não apareceu em 20 s.
- **Sem Blender na imagem:** depois de copiar, o A6 procuraria o Python do Blender em `.venv/`/`envs/` para gerar o
  `.glb`; essas pastas saem pelo `.dockerignore`, então o `.glb` não é gerado na placa.

## Vídeo da tela e P4 real (04/12/2026; ainda não rodado na placa)

**Vídeo da tela.** O A6 `bc08735` tem um vídeo na tela ("Pseudo-P6"): toca `A6_VIDEO_PATH` em laço, com a posição
`(agora − início da sessão − 3 s) % duração`, pelo último `ods.session.started`. O padrão do A6
(`avatar/saida/traj_f9b74625d5.mp4`) não entra na imagem: o `.dockerignore` da APL-2 tira os `.mp4`.

- O one-shot `a6-videos` **copia** `A6_VIDEOS` (padrão `INV2.mp4`) da pasta `A6_VIDEOS_DIR` (a da SIS-2, só
  leitura) para o volume `a6-videos`, montado em `/videos` no A6 (só leitura). Copia só o que mudou.
- `A6_VIDEO_PATH=/videos/INV2.mp4` (no `a6.env`): o caminho **dentro do container**. Para outro vídeo:
  `./a6.sh video outro.mp4` (nome da pasta da SIS-2) ou `./a6.sh video /caminho/na/placa.mp4`, depois
  `A6_VIDEO_PATH=/videos/<nome>` no `a6.local.env` e `./a6.sh subir`.
- `./a6.sh video` sem argumento lista o volume e mostra o `/video/estado` do A6.

**P4 real.** Com `I4_FONTE=p4` na `inf_i4` (ver `validacao/inf_i4/GUIA-BUILD-INF-I4.md`, §3.1), o P4 da SIS-2 toca
o `INV2.mp4` em laço e publica `ods.session.started`: a tela do A6 fica no mesmo quadro que o I4 vê.

```bash
cd /opt/ods/p3-main/builds/inf_i4 && echo 'I4_FONTE=p4' >> inf_i4.local.env && ./inf_i4.sh subir
cd ../a6 && ./a6.sh subir           # cria o volume e copia o INV2.mp4 (one-shot a6-videos)
./a6.sh p4 iniciar                  # P4 real em laço; a tela sincroniza
./a6.sh testar                      # com o P4 real: liga por A6_TESTE_P4_S (60 s) e confere também a tela
./a6.sh p4 parar
```

Itens novos do `./a6.sh testar`:

| Item | P4 simulado | P4 real | O que confere |
|---|---|---|---|
| T-A6V | PASSOU | PASSOU | `/video/estado` com o vídeo e `/video/arquivo` respondendo (200/206) |
| T-A6P | AVISO | PASSOU | a sessão no `/video/estado` é a do `ods.session.started` do P4 real (o simulado não publica) |
| T-P4S | P4 simulado tocou até o fim | P4 real tocou a janela inteira em laço | |

## Na placa

- **03/12/2026, 1ª execução** (Kafka da placa): **PASSOU 8, FALHOU 2, AVISO 2**
  ([`evidencias/aceite-a6-20261203-1806-terminal.txt`](evidencias/aceite-a6-20261203-1806-terminal.txt)). A6 ↔ S6
  funcionou de ponta a ponta (comando do A6, resposta do S6 real com `correlation_id`, consumida pelo A6). **T-I4 e
  T-A6I falharam:** o I4 não publicou nenhum sinal. Causa (conferida no código do I4 e reproduzida com o
  `SignSegmenter` real): o I4 só fecha um sinal ao receber um quadro novo (mão abaixada 5 s, pessoa perdida 1,5 s ou
  6 s de sinal), e o `INV2.mp4` tem 104 quadros (~3,5 s): quando o vídeo acaba, o P4 simulado parava de mandar
  quadros e o sinal ficava aberto. **Correção no P3:** o P4 simulado manda `I4_CAUDA_S` (3 s) de quadros pretos
  depois do vídeo, na mesma sessão (câmera ligada sem ninguém); o I4 perde a pessoa e fecha o sinal no último quadro
  real. Ainda não rodada na placa: atualizar o clone, `../inf_i4/inf_i4.sh parar && ./a6.sh` (recria o p4-sim) e
  `./a6.sh testar`.
- **03/12/2026, 2ª execução** (com a cauda, `d3e0457`): **PASSOU 9, FALHOU 1, AVISO 2**
  ([`evidencias/aceite-a6-20261203-1829-terminal.txt`](evidencias/aceite-a6-20261203-1829-terminal.txt)). **A cauda
  funcionou:** 104 quadros do vídeo + 91 pretos, e o I4 publicou 1 `ods.i4.sign` (T-I4 PASSOU). **T-A6I falhou:**
  nenhum "I4 -> A6" no log do A6. Causa provável (código do A6): o `evaluate_incoming_i4_sign` chama a API Qwen3
  **antes** de registrar o sinal, dentro do laço do consumidor (`QWEN3_TIMEOUT` 60 s por tentativa, mais novas
  tentativas em 429/503), e o teste só esperava 30 s depois do vídeo; a T-QW também não viu nenhuma frase.
  **Correção no teste:** com sinais publicados, ele espera o "I4 -> A6" por até `A6_TESTE_A6I_S` (180 s) e, se
  faltar, diz se o A6 ainda esperava a Qwen3 (nenhuma linha `[QWEN3]`). Simulado com `docker` falso: o registro
  atrasado passa; sem registro, falha com o motivo. Para conferir na placa:
  `docker logs --since 30m ods-a6-a6-1 2>&1 | grep -E "I4 -> A6|QWEN3"`.
- **03/12/2026, 3ª execução** (`e4379c4`): **PASSOU 11, FALHOU 0, AVISO 1**
  ([`evidencias/aceite-a6-20261203-183523.txt`](evidencias/aceite-a6-20261203-183523.txt)). **Cadeia inteira na
  placa:** P4 simulado → I4 (1 sinal: `DESCONHECIDO`, conf 0,18, do modelo geral) → A6 → Qwen3 ("O desconhecido.")
  e A6 → S6 real → A6. Só o AVISO da tela com o S6 simulado (defeito do A6). `./a6.sh repos`
  ([`evidencias/repos-a6-20261203-183654.txt`](evidencias/repos-a6-20261203-183654.txt)): R-S6 10/1 (como no
  notebook), R-I4 **66 passed** (pyarrow 17.0.0 + numpy 1.26.4: a fixação resolveu os 3 de parquet), R-A6 "tempo
  esgotado" (o script perdeu a resposta). Com a conferência pelo Kafka (`bb3b5a5`): **R-A6 AVISO**, o S6 respondeu
  ao `correlation_id` do script e o script perdeu a resposta
  ([`evidencias/repos-a6-20261203-193307.txt`](evidencias/repos-a6-20261203-193307.txt)).

## Limitações (defeitos das equipes; sem contorno sem editar o código)

- **A6 (APL-2): a tela mostra o S6 simulado.** `translate_pt_to_libras` (`servidor_a6.py`) publica o comando
  ao S6 real, mas monta a resposta da tela com `mock_service.handle_s6_synthesis_command`. A resposta real só vai
  ao log. Correção sugerida: esperar a `ods.s6.synthesis.reply` com o `correlation_id` do comando (o consumidor
  já a recebe) e ler a trajetória pelo `trajectory_ref` (volume do S6 compartilhado, como o próprio S6 sugere).
- **A6:** grupo do Kafka fixo no código (`A6-libras-correcao`); captura de léxico também respondida pelo simulado.
- **A6: chave da API Qwen3 pública** no repositório (`.env`, `qwen3-frases-deploy/api_key.txt`, padrão no
  código). Recomendado trocar a chave. A build aceita outra em `a6.secrets.env`.
- **I4 (INV-2):** o perfil `jetson` do compose deles passa `--expr-model models/expression_model_v1.pt`, caminho
  que não existe no container (os modelos ficam em `/models`): a build usa `--expr-rules padrao`. O `pyarrow`
  segue sem teto (a build fixa 17.0.0). O modo calibrado só abre webcam/stream local e vale para o Lucas.
  Três testes do S6 no repositório `i4` importam o pacote `s6`, que não existe lá.
- **Câmera real:** o I4 lê o P4 simulado. Para a IMX519 pelo P4 da SIS-2, combinar com ela (o P3 não roda nem
  altera o P4 da `sys2`).

## Validação feita (03/12/2026, notebook, fora da placa)

- S6 `6cac9d6` real, sem Kafka: léxico de 20 sinais em 1,4 s; `ALUNO BANCO HOJE` + `INTERROGATIVA_SN` → resposta
  conforme (257 quadros, `HOJE` em `unknown_signs`); versão de léxico errada → `UNKNOWN_LEXICON_VERSION`.
- A6 `f9bd2d8` ↔ S6 `6cac9d6` com o código real das duas equipes: o comando do A6 passa no validador do S6; a
  resposta do S6 passa no validador do A6 e é avaliada (`status OK`, `trajectory_ref`).
- I4 `d003f95` → A6: sinais e marcador montados com o `ods_bus` do I4 passam no validador do A6 e são processados.
- `./a6.sh testar` com `docker` e `curl` falsos e as mensagens reais acima: cenário bom PASSOU 11, AVISO 1
  (T-A6M); cenário com defeitos (S6 mudo, I4 sem sinais, grupos vazios, mensagem descartada) aponta as falhas.
- `bash -n` dos scripts; compose conferido por YAML e interpolação. **Falta:** `docker compose config` real,
  `shellcheck`, construção das imagens e execução na placa.

# Manual da build `a6`: subir, rodar o vídeo e testar

Cadeia do A6 (Libras) inteira na Jetson, no Kafka da placa (`172.18.4.56:9093`):

```
P4 simulado ──INV2.mp4──> I4 ──sinais──> A6 ──comando──> S6
(build inf_i4)          (inf_i4)       (a6)  <──resposta──  (a6)
```

- **A6** (APL-2): o tradutor, com página web na porta 8086.
- **S6** (INV-2): síntese de Libras (português → trajetória de sinais).
- **I4** (INV-2): reconhece sinais no vídeo e publica em `ods.i4.sign`.
- **P4 simulado** (P3): toca um vídeo para o I4 quando você pede.

A build `a6` sobe o A6 e o S6. O I4 e o P4 simulado ficam na build `inf_i4`, que o `./a6.sh` sobe antes se ela
não estiver de pé.

Todos os comandos abaixo rodam **na placa**, dentro de `/opt/ods/p3-main/builds/a6`.

## 1. Antes de começar

```bash
cd /opt/ods/p3-main && git fetch && git checkout --detach origin/main   # atualiza os scripts
cd builds/a6
df -h /                                                         # precisa de pelo menos 4 GB livres
docker ps --filter name='^kafka$' --format '{{.Status}}'        # o Kafka da turma tem de estar "Up"
```

O `/opt/ods/p3-main` fica sem branch de propósito. Use sempre `git checkout --detach origin/main`, nunca `git pull`.

## 2. Subir

```bash
./a6.sh          # sobe a inf_i4 (se faltar), o S6 e o A6, e espera tudo ficar pronto
./a6.sh status   # containers, consumidores no Kafka, memória e disco
```

Fica pronto quando aparecem estas três linhas:

```
✔ S6 ouvindo ods.s6.synthesis.command (léxico lexicon-a6-1.3, grupo S6-synthesis-jetson)
✔ tradutor do A6: http://172.18.4.56:8086
✔ A6 consumindo no Kafka 172.18.4.56:9093 (grupo A6-libras-correcao)
```

Na 1ª vez, ou depois de `./limpar.sh --imagens`, as imagens são construídas e demora vários minutos. Depois de
construir, rode `sudo fstrim -v /` para o cartão SD não ficar lento.

## 3. Abrir o tradutor

No navegador de um computador da rede do laboratório: **http://172.18.4.56:8086**

- **Português → Libras:** digite uma frase. O A6 manda o pedido ao S6. A tela mostra a resposta do S6 simulado
  dentro do A6, não a do S6 real (defeito do A6, ver a seção 7).
- **Libras → português:** os sinais que o I4 reconhece no vídeo aparecem na coluna "Libras → Português (I4 → A6)".

Pelo terminal, sem o navegador:

```bash
./a6.sh traduzir "o aluno foi ao banco"   # mostra o comando enviado, as glosas e a trajetória
```

## 4. Rodar o vídeo

```bash
./a6.sh tocar                # toca o INV2.mp4 (o padrão)
./a6.sh tocar INV1.mp4       # outro vídeo da pasta da SIS-2 (/home/sys2/SIS-2/videos)
./a6.sh tocar /caminho/na/placa/meu.mp4   # um arquivo da placa fora dessa pasta (é copiado)
```

O que acontece:

1. O P4 simulado toca o vídeo no ritmo dele. O `INV2.mp4` dura uns 3,5 s.
2. Depois do vídeo, ele manda 3 s de quadros pretos. Sem isso, o I4 nunca fecha o último sinal (ele só fecha um
   sinal quando chega um quadro novo).
3. O I4 publica o sinal em `ods.i4.sign`.
4. Antes de mostrar o sinal, o A6 chama a API Qwen3 para montar a frase em português. Essa chamada pode levar
   até 60 s.

Para acompanhar:

```bash
../inf_i4/inf_i4.sh sinais           # os últimos sinais que o I4 fechou
../inf_i4/inf_i4.sh log p4-sim       # o P4 simulado ("tocando…", "fim de INV2.mp4: …")
./a6.sh log a6                       # o A6 ("I4 -> A6: SINAL EM TEMPO REAL", "[QWEN3] …"); Ctrl+C sai
```

**Vídeo em laço:** crie `../inf_i4/inf_i4.local.env` com a linha `I4_LACO=sim` e recrie a `inf_i4`
(`../inf_i4/inf_i4.sh parar && ../inf_i4/inf_i4.sh`). Para voltar, apague a linha e recrie de novo. Cuidado: em
laço, o A6 recebe sinais sem parar e chama a Qwen3 a cada um.

**Texto dos sinais:** o I4 usa o modelo geral, que segundo a INV-2 acerta pouco ao vivo. No `INV2.mp4` ele
costuma ler `DESCONHECIDO`, com confiança baixa. O teste confere se o sinal chegou, não o texto.

## 5. Testar

### Teste da cadeia: `./a6.sh testar`

Pede uma tradução, toca o `INV2.mp4` e confere cada elo pelo Kafka e pelos logs. Leva de 2 a 5 minutos. O
relatório fica em `resultados/aceite-a6-<data>.txt`.

| Item | Esperado | O que confere |
|---|---|---|
| T-A6C | PASSOU | A6 e S6 de pé, sem reinício |
| T-A6W | PASSOU | página do A6 no ar e léxico carregado |
| T-GRP | PASSOU | A6 e S6 consumindo no Kafka |
| T-A6S | PASSOU | o A6 mandou o comando ao S6 |
| T-S6 | PASSOU | o S6 real respondeu, no contrato |
| T-A6R | PASSOU | o A6 recebeu a resposta do S6 real |
| T-A6M | **AVISO** | a tela usa o S6 simulado (defeito do A6) |
| T-P4S | PASSOU | o vídeo tocou até o fim (104 quadros + 91 pretos) |
| T-I4 | PASSOU | o I4 publicou sinal |
| T-A6I | PASSOU | o A6 recebeu o sinal do I4 |
| T-A6D | PASSOU | o A6 não descartou mensagens |
| T-QW | PASSOU ou AVISO | frase em português pela Qwen3 (precisa de internet na placa) |

Resultado na placa em 03/12/2026: **PASSOU 11, FALHOU 0, AVISO 1**.

### Testes das equipes: `./a6.sh repos`

Roda os testes dos repositórios dentro das imagens. O pytest é instalado a cada vez, então a placa precisa de
internet. O relatório fica em `resultados/repos-a6-<data>.txt`. Para rodar só uma parte: `./a6.sh repos s6`,
`a6`, `i4` ou `i5`.

| Item | O que roda | Esperado |
|---|---|---|
| R-S6 | testes do S6 (ficaram no repositório do I4) contra o código do S6 | 10 passam, 1 falha: importação dupla da mesma classe, não um defeito da síntese |
| R-A6 | `testar_com_s6.py` da APL-2 (integração com o S6 pelo Kafka) | **AVISO**: o S6 responde (o P3 confere no Kafka), mas o script perde a resposta |
| R-I4 | suíte da INV-2 (`../inf_i4/inf_i4.sh repos`) | 66 passam |
| R-I5 | suíte da VER-4, na imagem da build `inf_i5` | 30 passam, 4 falham (conferido só no notebook): 2 pelo `librosa` e 2 pelo VAD sem o `torch` |

O R-I5 é o único que depende de outra build. O A6 não usa o I5, que só entra pela 6c. Ele precisa da imagem
`ods-i5-gpu`, construída pela `inf_i5`; se ela não estiver na placa, o R-I5 avisa e não roda.

### Teste só do I4: `../inf_i4/inf_i4.sh testar`

Toca o vídeo e confere o I4 sozinho: sinais fechados, sinais no Kafka e contrato. O relatório fica em
`../inf_i4/resultados/`.

## 6. Quando algo falha

| Sintoma | O que fazer |
|---|---|
| "Kafka não responde em 172.18.4.56:9093" | O container `kafka` é de outro grupo: confira com `docker ps -a --filter name='^kafka$'` e avise o dono. Não pare nem recrie esse container |
| "o I4 da inf_i4 ainda não lê o P4 simulado" | `../inf_i4/inf_i4.sh log i4`; se o I4 caiu, `../inf_i4/inf_i4.sh parar && ./a6.sh` |
| T-I4 falhou (nenhum sinal) | `grep -E "SESSÃO\|INÍCIO\|FIM" resultados/aceite-a6-*/i4.log` (a pasta do teste) |
| T-A6I falhou, "esperava a API Qwen3" | A Qwen3 está lenta ou fora do ar: `./a6.sh log a6` e procure `[QWEN3]` |
| T-S6 falhou | `./a6.sh log s6` |
| Disco abaixo de 4 GB | Pare e libere espaço. Não use `docker system prune -a` |
| Placa lenta depois de construir imagens | `sudo fstrim -v /` |

## 7. Limites conhecidos (defeitos das equipes)

- **A6:** a tela mostra o S6 simulado, não o real. O grupo do Kafka é fixo no código. A chave da Qwen3 está
  pública no repositório. A Qwen3 é chamada antes de cada sinal ser registrado, no mesmo laço que lê o Kafka.
- **A6, `testar_com_s6.py`:** perde a resposta do S6 e sempre termina como se tivesse dado certo.
- **I4:** só fecha um sinal ao receber quadro novo (por isso os quadros pretos). O modelo geral acerta pouco ao
  vivo. A câmera real pelo P4 da SIS-2 não foi testada: a entrada é sempre um vídeo pelo P4 simulado.
- **S6:** o repositório não tem testes próprios.

## 8. Parar e remover

```bash
./a6.sh parar                      # derruba o A6 e o S6 (a inf_i4 continua de pé)
../inf_i4/inf_i4.sh parar          # derruba o I4 e o P4 simulado
./limpar.sh                        # remove containers e rede do A6/S6 (volumes ficam)
./limpar.sh --imagens              # também as imagens ods-a6 e ods-s6; depois: sudo fstrim -v /
./limpar.sh --dados                # também as trajetórias do S6 (pede para digitar "a6")
```

Nenhum desses comandos toca no Kafka da turma, nas pastas da SIS-2 ou nos relatórios em `resultados/`.

Guia técnico com o histórico: [`validacao/a6/GUIA-BUILD-A6.md`](../../validacao/a6/GUIA-BUILD-A6.md).

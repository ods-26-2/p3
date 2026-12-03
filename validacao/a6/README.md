# Validação do A6

Validação do A6 · Libras / acessibilidade (APL-2) no nível do sistema, na build `builds/a6/` do P3.
O contexto geral está em [`../README.md`](../README.md); o resultado e a análise, em [`RELATORIO-VALIDACAO.md`](RELATORIO-VALIDACAO.md).

**Situação atual (03/12/2026):** build refeita (decisão do usuário): a cadeia do A6 inteira na placa, no
Kafka da turma da placa, sobre a build `inf_i4`. Guia: [`GUIA-BUILD-A6.md`](GUIA-BUILD-A6.md). Validada só no
notebook (A6 ↔ S6 e I4 → A6 com o código real das equipes; `./a6.sh testar` com `docker` falso); **ainda não
rodada na Jetson**.

## O que é o A6 (como aparece na Jetson)

| Serviço | Projeto | Imagem | Porta | Observação |
|---|---|---|---|---|
| `a6` | `ods-a6` | `ods-a6:<A6_REF>` | 8086 | tradutor (APL-2), `--no-mock`, Dockerfile da equipe |
| `s6` | `ods-a6` | `ods-s6:<S6_REF>` | — | síntese de Libras (INV-2), repositório `s6`, Dockerfile da equipe |
| `i4` | `ods-inf_i4` | `ods-i4-p3:<I4_REF>` | — | I4 ao vivo (modelo geral), base da build |
| `p4-sim` | `ods-inf_i4` | `ods-i4-p3:<I4_REF>` | — | P4 simulado: toca o `INV2.mp4` quando pedido |

O código fica nos repositórios das equipes; a composição, em `builds/a6/` e `builds/inf_i4/`.

## As três verificações

| Nível | Comando | O que cobre |
|---|---|---|
| Sistema (S1–S9) | `../validacao-geral/validar-sistema.sh a6` | contêineres, memória, portas, volumes, reinício, imagens, disco, segredos, logs |
| Fluxo pela API (F) | `./validar-a6-fluxo.sh` | ver abaixo |
| Aceitação pelo Kafka (T) | `cd ../../builds/a6 && ./a6.sh testar` | A6 → S6 real → A6 e vídeo → I4 → A6 no Kafka da placa, com o validador de envelope da INV-2 |

O fluxo pela API cobre:
- página e estado (Kafka, léxico).
- tradução português -> Libras.
- 404 de rota inexistente.
- trajetória gravada no volume do S6.

## Como executar

```bash
cd /opt/ods/p3-main/builds/a6 && ./a6.sh           # sobe a inf_i4 (se faltar), o S6 e o A6; não derruba nada
cd /opt/ods/p3-main/validacao
./validacao-geral/validar-sistema.sh a6               # S1–S9 (acrescente --queda <serviço> para o teste de queda)
./a6/validar-a6-fluxo.sh                           # fluxo pela API
cd ../builds/a6 && ./a6.sh testar                  # aceitação; relatório em builds/a6/resultados/
```

Cada script grava a saída com data em `evidencias/` (o teste de aceitação grava em `builds/a6/resultados/`;
copie o `.txt` para `evidencias/` ao registrar a validação). Código de saída = número de falhas.

## Arquivos

| Arquivo | Para que serve |
|---|---|
| `validar-a6-fluxo.sh` | Fluxo pela API, com dados de teste removidos ao final |
| `RELATORIO-VALIDACAO.md` | Critérios, resultado esperado, resultado obtido e histórico |
| `evidencias/` | Saídas das execuções, com a data no nome |

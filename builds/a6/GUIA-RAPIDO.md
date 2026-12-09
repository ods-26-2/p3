# Guia rápido — `a6` (A6 + S6, Libras, cadeia inteira na placa)

**Atende:** A6 (Libras), inteiro na placa: P4 simulado → I4 (`inf_i4`) → A6 ↔ S6.
**Kafka:** o **da placa**, `172.18.4.56:9093`.
**Onde rodar:** na placa, em `/opt/ods/p3-main/builds/a6`.
**Tradutor (página web):** `http://172.18.4.56:8086`.

## Está tudo bem?

```bash
./a6.sh status
```

Confira: `a6` e `s6` com `running`, e a base `inf_i4` (`i4`, `p4-sim`) de pé.

## Disparar

```bash
./a6.sh tocar                    # toca o vídeo no P4 simulado: os sinais do I4 chegam ao A6
./a6.sh traduzir "bom dia"       # português → Libras: o A6 manda o pedido ao S6
./a6.sh video                    # vídeos copiados para o A6 (/videos) e o que a tela toca (A6_VIDEO_PATH)
./a6.sh video outro.mp4          # copia outro vídeo da pasta da SIS-2 (ou um caminho na placa) para /videos
./a6.sh trajetoria               # confere se o A6 gravou a última trajetória do S6 (se faltar, copia do Kafka)
```

Containers com nome fixo: `ods-a6` e `ods-s6` (`A6_CONTAINER`, `S6_CONTAINER` no `a6.env`). A trajetória do S6 vai
pelo Kafka (`ods.s6.synthesis.trajectory`); desde o A6 `9b6f0fa` (08/12) ele assina o tópico, grava
`/app/avatar/entry/traj_<id>.json` e a tela a mostra (sem o S6 simulado). O I4 da `inf_i4` roda no **modo calibrado**
(`I4_MODO`): só sinais reconhecidos das pessoas calibradas (`hugo,lucas,giulia`) chegam ao A6.

**Com o P4 real da SIS-2** (`I4_FONTE=p4` na `inf_i4`): `./a6.sh p4 iniciar` toca o `INV2.mp4` em laço e a tela do
A6 sincroniza pela sessão dele; `./a6.sh p4 parar` para (em laço, chegam sinais sem parar). Guia: `validacao/a6/GUIA-BUILD-A6.md`.

## Onde verificar

- **Logs:** `./a6.sh log a6` (sinais recebidos e frases da Qwen3) e `./a6.sh log s6` (pedidos atendidos).
- **Na página do tradutor:** a tradução aparece na tela, com a trajetória do S6 real (A6 `9b6f0fa`).
- **Sinais do I4:** `../inf_i4/inf_i4.sh sinais`.

## Testar

```bash
./a6.sh testar          # cadeia inteira → resultados/aceite-a6-*.txt
./a6.sh repos           # testes das equipes (S6, A6, I4) → resultados/repos-a6-*.txt
```

Esperado no `testar` (A6 `184228b` com Blender, S6 `330d69b` com léxico de 94 sinais, I4 `b8b1ba0` calibrado com expressões, P4 simulado): **PASSOU 16, FALHOU 0,
AVISO 1** (T-A6P); **13/0/4** se a pessoa do vídeo não estiver calibrada (T-I4, T-A6I e T-QW em AVISO). Ainda não
rodado na placa. Última execução: 11/0/1 em 03/12.

## Problemas comuns

- **O A6 demora a registrar um sinal:** antes de registrar, ele chama a API Qwen3 na internet, e cada tentativa pode levar
  até 60 s.

Passo a passo completo: [`MANUAL.md`](MANUAL.md). Guia técnico: `validacao/a6/GUIA-BUILD-A6.md`.

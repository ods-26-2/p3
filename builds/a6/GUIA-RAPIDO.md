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
./a6.sh trajetoria               # lê a última trajetória do S6 no Kafka e a copia para o A6 (docker cp → ods-a6)
```

Containers com nome fixo: `ods-a6` e `ods-s6` (`A6_CONTAINER`, `S6_CONTAINER` no `a6.env`). Desde o S6 `d06db83`, a
trajetória vai pelo Kafka (`ods.s6.synthesis.trajectory`); o A6 `534db9c` ainda não assina esse tópico, então ela
não chega a ele sozinha (o `./a6.sh testar` avisa no T-A6T) até a APL-2 atualizar o A6.

**Com o P4 real da SIS-2** (`I4_FONTE=p4` na `inf_i4`): `./a6.sh p4 iniciar` toca o `INV2.mp4` em laço e a tela do
A6 sincroniza pela sessão dele; `./a6.sh p4 parar` para (em laço, chegam sinais sem parar). Guia: `validacao/a6/GUIA-BUILD-A6.md`.

## Onde verificar

- **Logs:** `./a6.sh log a6` (sinais recebidos e frases da Qwen3) e `./a6.sh log s6` (pedidos atendidos).
- **Na página do tradutor:** a tradução aparece na tela. Atenção: a tela ainda usa o S6 **simulado** do próprio A6
  (defeito do A6). A resposta do S6 real só aparece no log.
- **Sinais do I4:** `../inf_i4/inf_i4.sh sinais`.

## Testar

```bash
./a6.sh testar          # cadeia inteira → resultados/aceite-a6-*.txt
./a6.sh repos           # testes das equipes (S6, A6, I4) → resultados/repos-a6-*.txt
```

Esperado no `testar` (S6 `d06db83`, P4 simulado): **PASSOU 13, FALHOU 0, AVISO 3**: a tela com o S6 simulado
(T-A6M), a trajetória que o A6 ainda não recebe (T-A6T) e a sessão do P4 real (T-A6P). Última execução: 11/0/1 em 03/12.

## Problemas comuns

- **O A6 demora a registrar um sinal:** antes de registrar, ele chama a API Qwen3 na internet, e cada tentativa pode levar
  até 60 s.

Passo a passo completo: [`MANUAL.md`](MANUAL.md). Guia técnico: `validacao/a6/GUIA-BUILD-A6.md`.

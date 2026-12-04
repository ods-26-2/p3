# Guia rápido — `inf_a2` (I6, leitura de QR)

**Atende:** A2 (acesso), sozinho. O I6 lê em laço um vídeo com o QR de um crachá válido para o A2 e publica o código.
**Fonte (desde 04/12/2026):** a **câmera do P4** (`I6_SOURCE_MODE=CAMERA`, `imx519`, `source_id` `imx519`). O vídeo de QR
abaixo só vale com `I6_SOURCE_MODE=direto` no `inf_a2.local.env`. Com a câmera, o A2 só abre a catraca se tiver o
`imx519` no `catracas.json`; para testar, mostre um QR à câmera durante o `./inf_a2.sh testar`.
**Kafka:** o da nuvem. Tópico `ods.i6.code_read`, câmera `cam0` (ligada à `catraca-01` no A2).
**Onde rodar:** na placa, em `/opt/ods/p3-main/builds/inf_a2`.

## Está tudo bem?

```bash
./inf_a2.sh status
```

Confira: `i6` com `running` e 0 reinícios, e a **validade do QR**. O crachá de teste vale 30 dias; o QR atual vale até
27/12/2026.

## Disparar

Nada a disparar: o I6 é contínuo. Para gerar um QR novo (perto de vencer, ou depois de trocar a chave):

```bash
./inf_a2.sh qr
```

A chave AES é a de teste do A2 (`"a"` × 32), a mesma que o web-app do A2 usa. Para usar outra, ponha `A2_AES_KEY` no
`inf_a2.secrets.env` (veja o `.exemplo`) e rode `./inf_a2.sh qr`.

## Onde verificar

- **Log do I6:** `./inf_a2.sh log`.
- **Mensagens no Kafka:** `./inf_a2.sh contar`. `ods.i6.code_read` sobe sem parar.

## Testar

```bash
./inf_a2.sh testar      # espera leituras novas e confere: QR aceito pelas regras do A2, atraso, contrato
                        # → resultados/aceite-inf_a2-*.txt
```

Esperado: **PASSOU 5, FALHOU 0** (última vez: 02/12).

## Problemas comuns

- **A2 recusa o crachá:** o QR venceu (`./inf_a2.sh status`) ou a chave do A2 da nuvem mudou. Gere de novo com
  `./inf_a2.sh qr`.

Guia completo: `validacao/inf_a2/GUIA-BUILD-INF-A2.md`.

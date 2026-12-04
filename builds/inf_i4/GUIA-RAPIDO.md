# Guia rápido — `inf_i4` (I4, Libras, com P4 simulado)

**Atende:** a cadeia do A6 (Libras), que roda inteira na placa: é a base da build `a6`.
**Kafka:** o **da placa**, `172.18.4.56:9093` (não o da nuvem).
**Onde rodar:** na placa, em `/opt/ods/p3-main/builds/inf_i4`. Normalmente você usa a `a6`, que sobe esta build sozinha.

## Está tudo bem?

```bash
./inf_i4.sh status
```

Confira: `i4` e `p4-sim` com `running` e 0 reinícios.

## Disparar

O I4 só reconhece sinais quando o P4 simulado toca um vídeo:

```bash
./inf_i4.sh tocar                # toca o vídeo padrão (INV2.mp4 da pasta da SIS-2)
./inf_i4.sh tocar outro.mp4      # um vídeo da pasta da SIS-2, ou um caminho na placa
```

Depois do vídeo, o P4 simulado manda 3 s de quadros pretos. Eles fazem o I4 fechar o último sinal.

**Com o P4 real da SIS-2** (`I4_FONTE=p4` no `inf_i4.local.env` e `./inf_i4.sh subir`):

```bash
./inf_i4.sh p4 iniciar           # toca o INV2.mp4 em laço (sudo; roda como sys2) e reinicia o i4
./inf_i4.sh p4 status            # PID, sessão, socket
./inf_i4.sh p4 parar             # pare quando não estiver usando: em laço, o I4 publica sem parar
```

O I4 não reconecta sozinho: se o P4 real cair, rode `./inf_i4.sh p4 iniciar` de novo.

## Onde verificar

- **Sinais reconhecidos:** `./inf_i4.sh sinais 20` (do log do I4).
- **Logs:** `./inf_i4.sh log i4` ou `./inf_i4.sh log p4-sim`.
- **Mensagens no Kafka:** `./inf_i4.sh contar`. Sobe `ods.i4.sign`.

## Testar

```bash
./inf_i4.sh testar      # toca o vídeo de teste e confere sinais e contrato → resultados/aceite-inf_i4-*.txt
                        # (com I4_FONTE=p4: liga o P4 real por 60 s e confere sessão, sinais e contrato)
./inf_i4.sh repos       # suíte de testes da INV-2 dentro da imagem (66 passaram em 03/12)
```

## Problemas comuns

- **Nenhum sinal:** o modelo geral reconhece pouco. No teste, o sinal saiu como `DESCONHECIDO` (confiança 0,18). Mesmo
  assim ele é publicado, e a cadeia funciona.

Guia completo: `validacao/inf_i4/GUIA-BUILD-INF-I4.md`.

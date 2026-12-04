# Guia rápido — `inf_a8` (I7, leitura de placas)

**Atende:** A8 (estacionamento), sozinho. O I7 lê o `cam0.mp4` em laço e publica as placas sem parar.
**Kafka:** o da nuvem. Tópico `ods.i7.plate_read`, câmera `cam-entrada`.
**Onde rodar:** na placa, em `/opt/ods/p3-main/builds/inf_a8`.

## Está tudo bem?

```bash
./inf_a8.sh status
```

Confira: `i7` com `running` e 0 reinícios, e o número de voltas do vídeo subindo.

## Disparar

Nada a disparar: o I7 é contínuo. Para ver as últimas placas lidas:

```bash
./inf_a8.sh placas 20
```

O I7 só publica leituras com confiança de 0,9 ou mais, e uma por carro a cada 10 s.

## Onde verificar

- **Log do I7:** `./inf_a8.sh log`.
- **Mensagens no Kafka:** `./inf_a8.sh contar`. `ods.i7.plate_read` sobe a cada volta do vídeo.

## Testar

```bash
./inf_a8.sh testar      # espera leituras novas e confere GPU (-fp16), source_id, atraso e contrato
                        # → resultados/aceite-inf_a8-*.txt
```

Esperado: **PASSOU 5, FALHOU 0** (última vez: 02/12).

## Problemas comuns

- **Container reiniciando:** o laço do vídeo está no comando do compose. Se o I7 falhar, o container sai e o Docker o
  religa. Veja `./inf_a8.sh log`.
- **Nenhuma placa válida:** o vídeo tem de ter placas brasileiras. O `VER5.mp4` da SIS-2 não tem; use o `cam0.mp4`.

Guia completo: `validacao/inf_a8/GUIA-BUILD-INF-A8.md`.

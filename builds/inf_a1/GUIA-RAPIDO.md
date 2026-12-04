# Guia rápido — `inf_a1` (I8 com o modelo real da VER-1)

**Atende:** A1 (indústria), **só quando alguém pede uma sessão ao I1**. Sem sessão, o I8 fica esperando e o A1 não recebe nada.
**Kafka:** o da nuvem. **Depende da `inf_a4`** de pé (o I1 dela acha as caixas; o I8 classifica cada uma).
**Onde rodar:** na placa, em `/opt/ods/p3-main/builds/inf_a1`.

## Está tudo bem?

```bash
./inf_a1.sh status
```

Confira: `i8` com `running` e 0 reinícios, e o log com `servico_iniciado` (`composition-sprint4-001`).

## Disparar (fazer o A1 receber eventos)

```bash
./inf_a1.sh i1          # sessão VER1 com o vídeo do I8 (240 quadros, o vídeo inteiro)
```

Use sempre este comando, e não o `../inf_a4/inf_a4.sh i1 VER1`: o I8 só analisa detecções do vídeo dele (`source_id`
`VER1-esteira`), porque recorta cada caixa do mesmo quadro que o I1 viu.

**Demora:** o I8 leva ~116 ms por peça na CPU. Uma sessão de 240 quadros gera ~470 eventos, que saem ao longo de ~2 minutos.

## Onde verificar

- **Log do I8:** `./inf_a1.sh log` (eventos publicados e descartados).
- **Mensagens no Kafka:** `./inf_a1.sh contar`. Sobe `ods.i8.piece_analysis`, o tópico que o A1 consome.
- **Sessão no I1:** `../inf_a4/inf_a4.sh log i1` (linha `Sessão 'VER1' encerrada`).

## Testar

```bash
./inf_a1.sh testar      # sessão completa + contrato pelo validador do A1 + latência → resultados/aceite-inf_a1-*.txt
./inf_a1.sh latencia    # só o tempo por peça do I8 na CPU da placa
```

Esperado no `testar`: **PASSOU 7, FALHOU 0** (última vez: 03/12). A latência I1 → I8 de ~65 s na mediana é esperada: é a
fila do I8, não um defeito do P3.

## Problemas comuns

- **T-I1 sem `peca`:** o modelo `app-industry` do I1 não achou as caixas. É recado para a MOD-1 e a VER-1.
- **Nenhum evento:** confira se a `inf_a4` está de pé (`../inf_a4/inf_a4.sh status`) e se o vídeo existe
  (`./inf_a1.sh video` copia de novo).

Guia completo: `validacao/inf_a1/GUIA-BUILD-INF-A1.md`.

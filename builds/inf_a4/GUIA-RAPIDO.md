# Guia rápido — `inf_a4` (I1 + I2, I3 sob demanda)

**Atende:** A4 (sozinho), e A5, A3 e A1 quando alguém pede uma sessão ao I1.
**Kafka:** o da nuvem, `34.66.235.91:9093`. O container `kafka` da placa tem de ficar de pé; a build nunca o para.
**Onde rodar:** na placa, em `/opt/ods/p3-main/builds/inf_a4`.

## Está tudo bem?

```bash
./inf_a4.sh status
```

Confira na saída:
- `i1` e `i2` com `running` e o I1 com 0 reinícios;
- a linha "o container do I1 monta o /tmp da placa só leitura";
- as quatro engines com ✔, e pelo menos 4 GB livres no disco.

## Disparar o I1

O I1 só trabalha quando recebe um pedido (`START`) em `ods.i1.command`. O A4 manda os pedidos dele sozinho. Para as outras
equipes, quem pede é o P3:

| Para | Comando | Vídeo usado |
|---|---|---|
| A5 (EPI) | `./inf_a4.sh i1 VER3 5000` | `VER3.mp4` da pasta da SIS-2 |
| A3 (monitoramento) | `./inf_a4.sh i1 VER6 5000` | `VER6.mp4` da pasta da SIS-2 |
| A1 (indústria) | `../inf_a1/inf_a1.sh i1` | vídeo do I8 (precisa ser esse: ver o guia da `inf_a1`) |
| A4 (teste à mão) | `./inf_a4.sh i1 INV1 150` | `INV1.mp4` |

O número é o máximo de quadros. Se for maior que o vídeo, a sessão acaba no fim dele. O I1 atende **uma equipe por vez**:
os pedidos entram numa fila.

Calibração da quadra do A4 (I3): `./inf_a4.sh i3`.

## Onde verificar

- **Log do I1:** `./inf_a4.sh log i1`. Cada sessão termina com uma linha `Sessão '<EQUIPE>' encerrada (<motivo>) | quadros
  publicados: N | … fps`. O motivo `error` com 0 quadros indica que o vídeo não abriu.
- **Mensagens no Kafka:** `./inf_a4.sh contar` (antes e depois do pedido): `ods.i1.detections` e `ods.i2.tracks` sobem.
- **Últimas sessões:** `./inf_a4.sh status` lista as 5 últimas.

## Testar

```bash
./inf_a4.sh testar      # pede INV1, confere I1 → I2, I3 e o contrato → resultados/aceite-inf_a4-*.txt
./inf_a4.sh repos       # suítes de teste do I1, I2 e I3 dentro das imagens
./inf_a4.sh p4          # com o P4 da SIS-2: quadros do P4 chegando ao I1 (pede sudo)
```

Esperado no `testar`: **PASSOU 10, FALHOU 0** (última vez: 03/12, I1 `0aa2c55`).

## Problemas comuns

- **Sessão com 0 quadros ou "não ficou pronto":** veja `./inf_a4.sh log i1`. Se o Kafka da nuvem caiu, o `kafka-topicos` sai
  com código 1 e o `i1` pode ficar `Created`: quando o broker voltar, `./inf_a4.sh` de novo.
- **Disco abaixo de 4 GB:** a subida para. Não apague imagens no escuro: veja o `journal.md` (limpeza de 04/12).
- **Dois I1:** se o I1 permanente (`builds/i1`) estiver de pé no mesmo broker, a build recusa subir: `../i1/i1.sh parar`.

Guia completo: `validacao/inf_a4/GUIA-BUILD-INF-A4.md`.

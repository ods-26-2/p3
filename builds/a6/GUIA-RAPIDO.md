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
```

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

Esperado no `testar`: **PASSOU 11, FALHOU 0, AVISO 1** (última vez: 03/12). O AVISO é o da tela com o S6 simulado.

## Problemas comuns

- **O A6 demora a registrar um sinal:** antes de registrar, ele chama a API Qwen3 na internet, e cada tentativa pode levar
  até 60 s.

Passo a passo completo: [`MANUAL.md`](MANUAL.md). Guia técnico: `validacao/a6/GUIA-BUILD-A6.md`.

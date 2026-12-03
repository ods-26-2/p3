# Guia — build `a8_min` (só a aplicação A8 na Jetson)

> **Build removida em 03/12/2026** (decisão do usuário): a pasta `builds/a8_min` saiu do repositório e as imagens saem da placa com o `limpar.sh --imagens` dela, rodado antes da atualização. Este guia e as evidências ficam como registro.

P3 / SIS-1, 01/12/2026. Para a demonstração de sexta, com o A8 rodando na placa.

## 1. O que sobe

| Serviço | Origem | Porta | Observação |
|---|---|---|---|
| `a8-mysql` | `mysql:8.4` | nenhuma | `database.sql` da `main` aplicado na criação do volume |
| `a8-backend` | `a8/backend` (`main` `c2fe14c`) | 3000 | consome `ods.i7.plate_read` na nuvem, grupo `A8-acesso-jetson`; `/api/health` |
| `a8-frontend` | `a8/frontend` (`main` `c2fe14c`) | 8081 | servidor do Expo; API em `http://JETSON_IP:3000` |

Não há I7 aqui: as leituras vêm do I7 contínuo da `inf_a8` (`cam0.mp4` em laço, `source_id` `cam-entrada`).
Pela VER-5 (e-mail de 01/12), o A8 não usa P4, I1, I2, S1, S2, S4 nem S5 (`MUDANCAS_VER5.md` do I7).

**Grupo próprio:** o A8 da nuvem consome o mesmo tópico com o grupo `A8-acesso`. O da placa usa `A8-acesso-jetson`,
e os dois recebem todas as leituras. Com o mesmo grupo, eles dividiriam as mensagens (cada carro iria para só um deles).

## 2. Subir

```bash
cd /opt/ods/p3 && git pull
cd builds
./ods.sh trocar a8_min      # sobe a inf_a8 antes; mantém inf_a1, inf_a2, inf_a4 e inf
# ou, só esta build, com a inf_a8 já de pé:
cd a8_min && ./a8_min.sh
```

- Na primeira subida, sem banco, o script cria o `a8_min.secrets.env` com senhas aleatórias. Guarde uma cópia:
  o banco fica com a senha da primeira subida.
- Construção: duas imagens Node (`ods-a8-backend:c2fe14c…`, `ods-a8-frontend:c2fe14c…`), algumas centenas de MB.
  Confira `df -h /` antes; o script para abaixo de 4 GB livres e roda `docker builder prune -af` depois.
- O banco começa **vazio**: cadastre empresa, usuário e veículos pela interface (`http://172.18.4.56:8081`).
  Sem cadastro, as leituras do `cam-entrada` dão `negado (nao_cadastrado)`. As placas do `cam0.mp4` aparecem em
  `../inf_a8/inf_a8.sh placas`. Para a demonstração, a VER-5 sugere cadastrar uma empresa e a placa **`OVK7900`**
  (do `cam0.mp4`). Ela passa a sair `liberado`, e a cancela simulada aparece no log (`./a8_min.sh decisoes`).
- De fora do Dcomp, o navegador alcança a placa por `200.17.66.56`: ponha `JETSON_IP=200.17.66.56` no
  `a8_min.local.env` e rode `./a8_min.sh parar && ./a8_min.sh`. O `EXPO_PUBLIC_API_URL` só aceita um endereço por vez.

## 3. Testar

```bash
./a8_min.sh testar     # → resultados/aceite-a8_min-<data>.txt
./a8_min.sh decisoes   # últimas decisões do backend ([KAFKA] … -> liberado/negado, [CANCELA] …)
```

| Teste | Esperado |
|---|---|
| T-A1 | `a8-mysql`, `a8-backend`, `a8-frontend` rodando, 0 reinícios |
| T-A2 | `/api/health` → 200 (consulta o banco) |
| T-A3 | interface do Expo responde em 8081 |
| T-A4 | log do backend: `consumidor ativo` com o broker da nuvem e `group.id A8-acesso-jetson` |
| T-A5 | o grupo tem membro no broker |
| T-A6 | I7 da `inf_a8` rodando |
| T-A7 | uma decisão nova no log em até 420 s (uma volta do vídeo mais a pausa) |
| T-A8 | nenhuma mensagem descartada pelo validador do A8 (AVISO se houver) |

## 4. Parar e limpar

```bash
./a8_min.sh parar               # o banco fica no volume
./limpar.sh --imagens           # também as imagens
./limpar.sh --dados             # também o banco (pede para digitar a8_min; faça o mysqldump antes)
```

## 5. Observações

- O clone `SRC_DIR/a8` é o mesmo da `builds/a8` antiga (`66af0ba`). Subir uma depois da outra muda o commit do clone.
  As imagens levam o commit na etiqueta e não se misturam.
- Para usar o Kafka da placa: `a8_min.local.env` e `inf_a8.local.env` com o mesmo broker (ver os `.exemplo`).
- Para usar o `source_id` com CNPJ (`<CNPJ>/cam-entrada`), troque o `I7_SOURCE_ID` no `inf_a8.local.env`. O A8 da
  nuvem também receberá esse formato e conferirá só a empresa desse CNPJ.
- Validado só no notebook: `bash -n`. Faltam `docker compose config`, `shellcheck` e a execução na placa.

# Instalação e uso

## Pré-requisitos

- OpenSSL 3 ou mais novo. No macOS, o `openssl` do sistema é LibreSSL, e os scripts precisam
  do OpenSSL 3. Instale com `brew install openssl` e confira com `openssl version`.
- Docker com Docker Compose.
- Python 3.9 ou mais novo, para os scripts das falhas.
- `testssl.sh`, para a etapa 5 e a falha 4 (`brew install testssl` no macOS).
- Wireshark, para a falha 7.

## Como rodar

Rode os comandos a partir da raiz do repositório.

### 1. Aponte os nomes da ficha para a máquina local

```bash
echo "127.0.0.1 intranet.rh-vertice.lab rh.vertice.lab" | sudo tee -a /etc/hosts
```

### 2. Crie a CA e os certificados

O OpenSSL pede senha várias vezes: ao criar cada chave de CA, ao assinar com ela e ao exportar
o `.p12`. Use senhas fortes e guarde todas fora do repositório.

```bash
chmod +x ca/*.sh
./ca/criar_ca.sh               # raiz + intermediária + CRLs
./ca/emitir_servidor.sh        # certificado do servidor e cadeia
./ca/emitir_cliente.sh admin   # certificado do administrador (admin.p12)
```

### 3. Gere as chaves da app

O `app/.env.example` lista as duas variáveis da app. Este comando cria o `app/.env` com uma
chave aleatória de 32 bytes para cada uma:

```bash
printf "CHAVE_SESSAO=%s\nCHAVE_MESTRA=%s\n" $(openssl rand -hex 32) $(openssl rand -hex 32) > app/.env
```

A app não sobe se alguma chave estiver vazia ou tiver tamanho diferente de 32 bytes.

### 4. Suba o nginx e a app

```bash
cd servidor && docker compose up -d --build
```

### 5. Prepare o ambiente Python dos scripts

```bash
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
```

Para parar tudo, rode `docker compose down` dentro de `servidor/`.

## Recomeçar do zero

O `scripts/limpar.sh` volta o laboratório ao estado inicial. Ele derruba os contêineres e apaga a
CA, os certificados, os dados da app, o `app/.env` e as marcações das etapas concluídas. Código,
caderno e documentação ficam como estão. Antes de apagar, o script pede que você digite `limpar`.

```bash
./scripts/limpar.sh            # mantém as saídas já gravadas em caderno/*/saidas/
./scripts/limpar.sh --saidas   # apaga também essas saídas
```

Depois, comece de novo com `./scripts/etapas.sh 1`. A CA apagada não tem como ser recuperada, e
qualquer certificado importado no navegador deixa de valer.

## Como usar

1. Instale `ca/raiz/raiz.crt` como autoridade confiável no navegador do laboratório, sem
   desativar nenhuma verificação. No Firefox, o caminho é Configurações → Privacidade e
   segurança → Certificados → Ver certificados → Autoridades → Importar. No macOS, Chrome e
   Safari usam o Acesso às Chaves.
2. Abra `https://intranet.rh-vertice.lab`, crie um usuário e faça login.
3. Envie um arquivo. A app guarda o arquivo cifrado em `app/dados/arquivos/<usuário>/`, e ele
   só volta legível pelo link de download.
4. Para entrar na área administrativa, importe `ca/clientes/admin.p12` no navegador, digite a
   senha do `.p12` e abra `https://intranet.rh-vertice.lab/admin`.

Rotas da app:

| Rota | Método | O que faz |
|---|---|---|
| `/` | GET | Página inicial: cadastro e login, ou a lista de arquivos de quem está logado |
| `/cadastro` | POST | Cria usuário (3 a 32 caracteres `a-z`, `0-9`, `_`; senha com 8 ou mais) |
| `/login` | POST | Confere a senha e cria o cookie de sessão |
| `/sair` | GET | Apaga o cookie |
| `/upload` | POST | Cifra e guarda o arquivo (até 10 MiB) |
| `/download/<nome>` | GET | Confere a integridade, decifra e entrega o arquivo |
| `/admin` | GET | Lista os usuários; exige certificado de cliente válido |
| `http://.../crl/*.crl` | GET | CRLs publicadas por HTTP (porta 80) |

## Problemas comuns

| Sintoma | Causa provável | O que fazer |
|---|---|---|
| `openssl` reclama de opções desconhecidas | É o LibreSSL do macOS | Instale com `brew install openssl` e confira com `openssl version` |
| `criar_ca.sh` diz que a CA já existe | O script não sobrescreve uma CA | Para recriar do zero, apague `ca/raiz`, `ca/intermediaria` e `servidor/certs` |
| Todo certificado de cliente recebe 400, até o válido | A CRL venceu (7 dias) | Rode `./ca/gerar_crl.sh` e recarregue o nginx (comando abaixo) |
| Certificado novo do servidor não aparece | O nginx ainda usa o anterior | Recarregue o nginx |
| App não sobe: `CHAVE_SESSAO precisa ter 32 bytes` | Falta o `app/.env` ou a chave está vazia | Rode o passo 3 de [Como rodar](#como-rodar) |
| `docker compose up` falha na porta 80 ou 443 | Outro serviço usa a porta | Pare o outro serviço |
| Login rápido demais depois de mudar o Argon2id | O usuário foi cadastrado com os parâmetros antigos | Cadastre um usuário novo |
| Navegador força HTTPS em `localhost` na falha 7 | O HSTS ficou gravado para `localhost` | Use `http://127.0.0.1:8080` |

Para recarregar o nginx sem derrubar o contêiner:

```bash
docker compose -f servidor/docker-compose.yml exec nginx nginx -s reload
```

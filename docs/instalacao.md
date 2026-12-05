# Instalação e uso

## Pré-requisitos

- OpenSSL 3 ou mais novo. No macOS, o `openssl` do sistema é LibreSSL, e os scripts precisam
  do OpenSSL 3. Instale com `brew install openssl` e confira com `openssl version`.
- Docker com Docker Compose.
- Python 3.9 ou mais novo, para os scripts das etapas e das falhas.
- `testssl.sh`, para a falha 4 (`brew install testssl` no macOS). A etapa 5 usa a imagem Docker
  dele quando ele não está instalado.
- Wireshark, para a falha 7.

## Passo a passo completo

Rode todos os comandos a partir da raiz do repositório. Os scripts de `scripts/` executam os
comandos de cada etapa, conferem a verificação e gravam a saída no caderno. Não rode à parte os
scripts de `ca/` (`criar_ca.sh`, `emitir_servidor.sh` e os outros): o `etapas.sh` já chama cada um
na etapa certa, e rodar de novo gera chaves que não batem com os certificados emitidos.

### 1. Prepare a máquina

```bash
# Nomes da ficha apontando para a máquina local (só na primeira vez)
echo "127.0.0.1 intranet.rh-vertice.lab rh.vertice.lab" | sudo tee -a /etc/hosts

# Ambiente Python dos scripts
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
```

Se o laboratório já rodou antes nesta máquina, comece do zero com `./scripts/limpar.sh` (veja
[Recomeçar do zero](#recomeçar-do-zero)).

### 2. Parte 1: rode as oito etapas, na ordem

```bash
./scripts/etapas.sh 1
./scripts/etapas.sh 2
# ... uma de cada vez, até
./scripts/etapas.sh 8
```

Cada etapa termina com a verificação do enunciado, item a item, marcado `[ok]` ou `[falhou]`. A
etapa só conta como concluída quando todos os itens passam, e o script recusa a etapa seguinte
enquanto isso não acontece. Se algum item falhar, corrija a causa e rode a mesma etapa de novo.

| Etapa | O que o script faz | O que ele pede | O que fazer depois |
|---|---|---|---|
| 1 | Confere o `.gitignore` e o README | Nada | Nada |
| 2 | Cria a CA raiz e a intermediária | A senha da raiz e a da intermediária, várias vezes (criar, confirmar e assinar) | Guarde as duas senhas fora do repositório |
| 3 | Emite o certificado do servidor e o `admin.p12` | A senha da intermediária e uma senha nova para o `.p12` | Nada |
| 4 | Emite e revoga um certificado descartável | A senha da intermediária e uma senha para o `.p12` do descartável | Nada |
| 5 | Cria o `app/.env` se faltar, sobe o nginx e a app e testa o TLS com `testssl.sh` | A senha do `sudo`, só se o `/etc/hosts` ainda não tiver os nomes | Instale `ca/raiz/raiz.crt` e importe `ca/clientes/admin.p12` no navegador (veja [Como usar](#como-usar)), e capture a tela do cadeado e do `/admin` |
| 6 | Mede o Argon2id (leva alguns minutos) e pausa | Que você coloque os valores indicados em `app/seguranca/senhas.py` e aperte Enter | Nada: o script reconstrói a app e mede o login |
| 7 | Confere o cookie e um token alterado | Nada | Capture o cookie `sessao` nas ferramentas de desenvolvedor do navegador |
| 8 | Envia um arquivo cifrado e altera um byte no disco | Nada | Nada |

Sem o `testssl.sh` instalado, a etapa 5 usa a imagem Docker dele. A intranet fica no ar em
`https://intranet.rh-vertice.lab` a partir da etapa 5.

### 3. Salve a versão estável

A Parte 2 começa da versão estável salva no Git:

```bash
git add .
git commit -m "Versão estável da Parte 1"
```

### 4. Parte 2: provoque as sete falhas

As falhas 5 e 6 rodam por script, sem mexer no servidor:

```bash
./scripts/falhas.sh 5
./scripts/falhas.sh 6
```

As falhas 1, 2, 3, 4 e 7 mexem em certificados, no `nginx.conf` ou no código, então cada uma roda
numa branch própria. Para cada uma:

1. Crie a branch: `git switch -c falha-N`.
2. Siga a entrada `caderno/falhas/0N-*.md` (os mesmos comandos estão em [`falhas.md`](falhas.md)):
   injeção, testes, correção e reteste.
3. Volte para a versão estável: `git switch main`.

Termine cada falha com a correção e o reteste antes de começar a próxima. Os certificados ficam
fora do Git, então nas falhas 1, 2 e 3 quem desfaz a injeção é o passo de correção da entrada
(emitir o certificado de novo), e não a troca de branch.

### 5. Preencha o caderno

Cada execução grava um arquivo novo em `caderno/etapas/saidas/` ou `caderno/falhas/saidas/`, com
data e hora no topo. Copie o trecho relevante para a seção Evidência da entrada e escreva a
conclusão. O formato está em [`caderno.md`](caderno.md).

### 6. Pare o laboratório

```bash
docker compose -f servidor/docker-compose.yml down
```

Para subir de novo sem refazer nada, rode `docker compose -f servidor/docker-compose.yml up -d`.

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
| A etapa 2 diz que a CA já existe | O `criar_ca.sh` não sobrescreve uma CA | Para recriar do zero, rode `./scripts/limpar.sh` |
| Todo certificado de cliente recebe 400, até o válido | A CRL venceu (7 dias) | Rode `./ca/gerar_crl.sh` e recarregue o nginx (comando abaixo) |
| Certificado novo do servidor não aparece | O nginx ainda usa o anterior | Recarregue o nginx |
| App não sobe: `CHAVE_SESSAO precisa ter 32 bytes` | Falta o `app/.env` ou a chave está vazia | Rode `./scripts/etapas.sh 5`, que cria o arquivo com chaves novas |
| `docker compose up` falha na porta 80 ou 443 | Outro serviço usa a porta | Pare o outro serviço |
| Login rápido demais depois de mudar o Argon2id | O usuário foi cadastrado com os parâmetros antigos | Cadastre um usuário novo |
| A etapa seguinte diz que a anterior não passou | A verificação da etapa anterior teve algum `[falhou]` | Corrija a causa e rode a etapa anterior de novo |
| O nginx não sobe depois de um reload, com erro de chave | Alguém rodou `ca/emitir_servidor.sh` à parte e a chave nova não bate com o certificado | Rode `./scripts/etapas.sh 3` de novo e recarregue o nginx (comando abaixo) |
| Navegador força HTTPS em `localhost` na falha 7 | O HSTS ficou gravado para `localhost` | Use `http://127.0.0.1:8080` |

Para recarregar o nginx sem derrubar o contêiner:

```bash
docker compose -f servidor/docker-compose.yml exec nginx nginx -s reload
```

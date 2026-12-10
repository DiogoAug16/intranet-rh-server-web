# Arquitetura

O nginx é a única porta de entrada. Ele negocia o TLS, confere o certificado de cliente e
repassa as requisições para a app FastAPI, que roda no uvicorn e fica só na rede interna do
Docker. Desligamos as páginas automáticas de documentação do FastAPI (`/docs`, `/redoc` e
`/openapi.json`), porque a intranet não precisa expor a descrição das rotas.

```mermaid
flowchart LR
    nav["Navegador do funcionário<br/>(raiz da CA instalada)"]
    adm["Navegador do admin<br/>(raiz + admin.p12)"]

    subgraph docker["Docker"]
        nginx["nginx<br/>portas 80 e 443"]
        app["App FastAPI (uvicorn)<br/>porta 5000, só interna"]
    end

    db[("app/dados/usuarios.db<br/>hashes Argon2id")]
    arq[("app/dados/arquivos/<br/>documentos cifrados")]
    env["app/.env<br/>CHAVE_SESSAO e CHAVE_MESTRA"]

    nav -- "HTTPS" --> nginx
    adm -- "HTTPS + certificado de cliente" --> nginx
    nginx -- "HTTP na rede interna" --> app
    app --> db
    app --> arq
    env -.-> app
```

## Componentes

| Parte | Tecnologia | Onde fica |
|---|---|---|
| Proxy e TLS | nginx (imagem `nginx:stable-alpine`) | `servidor/nginx.conf` |
| App web | FastAPI com uvicorn, em Python 3.12 (imagem `python:3.12-slim`) | `app/` |
| Páginas | Templates Jinja2 e uma folha de estilo | `app/templates/` e `app/static/` |
| Banco | SQLite, da biblioteca padrão do Python | `app/dados/usuarios.db` |
| Senhas | `argon2-cffi` | `app/seguranca/senhas.py` |
| Sessão | `hmac` e `hashlib`, da biblioteca padrão | `app/seguranca/sessao.py` |
| Arquivos cifrados | `cryptography` (AES-GCM) | `app/seguranca/cifragem.py` |
| CA | OpenSSL 3 ou mais novo, na máquina local | `ca/` |
| Contêineres | Docker Compose | `compose.yaml` |

## Caminho de uma requisição no nginx

```mermaid
flowchart TD
    req["Requisição chega ao nginx"] --> porta{"Porta?"}
    porta -- "80 (HTTP)" --> crl{"Caminho começa<br/>com /crl/?"}
    crl -- sim --> servecrl["Entrega a CRL"]
    crl -- não --> redir["301 para HTTPS"]
    porta -- "443 (HTTPS)" --> tls{"TLS 1.3 com curva<br/>e suíte da ficha?"}
    tls -- não --> recusa["Handshake recusado"]
    tls -- sim --> cert{"Navegador mandou<br/>certificado de cliente?"}
    cert -- "sim, inválido ou revogado" --> e400["400 em qualquer página"]
    cert -- "sim, válido" --> rota{"Caminho é /admin?"}
    cert -- não --> rota
    rota -- não --> appn["App FastAPI"]
    rota -- sim --> valido{"Certificado válido?"}
    valido -- sim --> appadm["App FastAPI /admin<br/>com o DN do certificado"]
    valido -- não --> e403["403"]
```

Com `ssl_verify_client optional`, o nginx aceita uma conexão sem certificado de cliente, mas
recusa um certificado inválido ou revogado. Esse caso termina em 400 já no nginx, em qualquer
página, antes de a requisição chegar ao bloco do `/admin`. Sem certificado, a conexão segue, e o
bloco do `/admin` devolve 403.

## Cadeia de certificados

A raiz assina só a intermediária e depois fica guardada, como se estivesse offline. A
intermediária emite os certificados do dia a dia. Se a chave da intermediária vazar, revogamos
só ela com a raiz e emitimos uma nova, sem trocar a raiz instalada nos navegadores.

```mermaid
flowchart TD
    raiz["CA raiz<br/>RSA 4096 · 12 anos<br/>chave protegida por senha"]
    inter["CA intermediária<br/>RSA 4096 · 6 anos · pathlen:0"]
    srv["Servidor<br/>ECDSA P-256 · 180 dias<br/>serverAuth + SANs da ficha"]
    cli["Cliente admin<br/>ECDSA P-256 · 60 dias<br/>clientAuth, entregue em .p12"]
    crlr["raiz.crl<br/>vale 180 dias"]
    crli["intermediaria.crl<br/>vale 7 dias"]

    raiz -- assina --> inter
    inter -- assina --> srv
    inter -- assina --> cli
    raiz -. publica .-> crlr
    inter -. publica .-> crli
```

## Rotas da app

| Rota | Método | Módulo | O que faz |
|---|---|---|---|
| `/` | GET | `rotas/contas.py` | Página inicial: cadastro e login, ou os arquivos de quem está logado |
| `/cadastro` | POST | `rotas/contas.py` | Cria usuário (3 a 32 caracteres `a-z`, `0-9`, `_`; senha com 8 ou mais) |
| `/login` | POST | `rotas/contas.py` | Confere a senha e cria o cookie de sessão |
| `/sair` | GET | `rotas/contas.py` | Apaga o cookie |
| `/upload` | POST | `rotas/arquivos.py` | Cifra e guarda o arquivo (até 10 MiB); exige login |
| `/download/<nome>` | GET | `rotas/arquivos.py` | Confere a integridade, decifra e entrega o arquivo; exige login |
| `/admin` | GET | `rotas/admin.py` | Lista os usuários; exige certificado de cliente válido |
| `/static/estilo.css` | GET | `main.py` | Folha de estilo das páginas |
| `http://.../crl/*.crl` | GET | `nginx.conf` | CRLs publicadas por HTTP, na porta 80 |

As rotas que exigem login usam a dependência `exigir_login`, de `rotas/dependencias.py`, que lê o
cookie de sessão e devolve 401 quando o token não confere ou expirou.

## Estrutura de pastas

```
.
├── README.md                 contexto, objetivo e visão geral
├── compose.yaml              contêineres: nginx + app
├── requirements.txt          dependências Python com versões fixas (app, scripts e testes)
├── .gitattributes            scripts .sh sempre com quebra de linha LF
├── .dockerignore             deixa chaves, .env e dados fora do build da app
├── ca/
│   ├── README.md             índice da CA
│   ├── openssl.cnf           configuração das duas CAs e das extensões
│   ├── criar_ca.sh           etapa 2: raiz, intermediária e CRL da raiz
│   ├── emitir_servidor.sh    etapa 3: certificado do servidor e cadeia
│   ├── emitir_cliente.sh     etapas 3 e 4: certificado de cliente e .p12
│   ├── gerar_crl.sh          etapa 4: CRL da intermediária
│   └── revogar.sh            revoga um certificado e recarrega o nginx
├── servidor/
│   ├── README.md             índice do servidor
│   └── nginx.conf            TLS 1.3, HSTS, mTLS e publicação da CRL
├── app/
│   ├── README.md             índice da app
│   ├── main.py               cria a app FastAPI e registra as rotas
│   ├── config.py             chaves do .env, caminhos e limites
│   ├── banco.py              SQLite com os usuários e os hashes
│   ├── paginas.py            templates Jinja e página inicial
│   ├── seguranca/
│   │   ├── senhas.py         Argon2id (etapa 6)
│   │   ├── sessao.py         token HMAC-SHA-256 (etapa 7)
│   │   └── cifragem.py       AES-GCM com uma DEK por arquivo (etapa 8)
│   ├── rotas/
│   │   ├── contas.py         início, cadastro, login e saída
│   │   ├── arquivos.py       upload e download
│   │   ├── admin.py          área administrativa
│   │   └── dependencias.py   usuário logado, como dependência do FastAPI
│   ├── templates/            páginas HTML (Jinja)
│   ├── static/estilo.css     estilo das páginas
│   ├── medir_argon2.py       etapa 6: medição dos parâmetros do Argon2id
│   ├── Dockerfile
│   └── .env.example          variáveis que a app precisa, sem valores
├── tests/
│   ├── README.md             índice dos testes
│   ├── conftest.py           chaves de teste e caminho de import
│   ├── test_sessao.py        etapa 7: token de sessão
│   └── test_cifragem.py      etapa 8: arquivos cifrados
├── falhas/
│   ├── README.md             índice dos scripts das falhas
│   ├── falha5_dicionario.py  ataque de dicionário: MD5 x SHA-256 x Argon2id
│   ├── falha6_nonce.py       nonce repetido no AES-GCM
│   ├── falha6_imagem.py      o mesmo nonce repetido, em imagem (Figura 2 do caderno)
│   ├── falha6_passo_a_passo.py  as contas da falha 6, uma por vez, com pausas
│   └── falha7_token.py       forja de token de sessão
├── caderno/
│   ├── README.md             índice das entradas
│   ├── modelo.md             modelo de entrada
│   ├── etapas/               entradas 01 a 08 e saidas/ dos scripts das etapas
│   └── falhas/               entradas 01 a 07 e saidas/ dos scripts das falhas
├── scripts/
│   ├── README.md             índice dos scripts
│   ├── etapas/               um script por etapa (01 a 08), todas.sh e comum.sh
│   ├── falhas/               um script por falha (01 a 07), todas.sh e comum.sh
│   ├── limpar.sh             volta o laboratório ao estado inicial
│   └── comum.sh              funções usadas pelos scripts das etapas e das falhas
└── docs/
    ├── README.md             índice e ordem de leitura
    ├── instalacao_e_uso.md   instalação, passo a passo, uso e problemas comuns
    ├── arquitetura.md        este documento
    ├── funcionamento.md      como cada etapa funciona
    ├── scripts.md            scripts e itens de verificação
    ├── falhas.md             as sete falhas controladas
    ├── glossario.md          termos e siglas
    └── referencias/          enunciado do trabalho e slides das aulas
```

A app segue a organização de "aplicações maiores" do FastAPI: o `main.py` só monta a app, cada
grupo de rotas fica no seu módulo em `rotas/`, e o que é criptografia fica isolado em
`seguranca/`, um módulo por etapa do enunciado.

## Arquivos gerados

Os scripts geram estes arquivos, e o `.gitignore` deixa todos fora do Git:

| Onde | O que fica lá |
|---|---|
| `ca/raiz/` | chave e certificado da raiz, CRL da raiz e banco de certificados emitidos |
| `ca/intermediaria/` | chave e certificado da intermediária, CSR e certificado do servidor, CRL |
| `ca/clientes/` | chave, certificado e `.p12` de cada cliente |
| `servidor/certs/` | o que o nginx lê: chave do servidor, cadeia, CAs, CRLs |
| `app/.env` | `CHAVE_SESSAO` e `CHAVE_MESTRA` |
| `app/dados/` | banco SQLite e documentos cifrados |
| `caderno/*/saidas/` | saídas dos scripts das etapas e das falhas e a captura `.pcap` da falha 7. Só as saídas citadas no caderno entram no Git, com `git add -f`; o `.pcap` nunca entra |

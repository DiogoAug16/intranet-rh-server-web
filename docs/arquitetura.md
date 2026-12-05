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

## Estrutura de pastas

```
.
├── README.md                 contexto, objetivo e visão geral
├── requirements.txt          dependências Python (app e scripts)
├── ca/
│   ├── openssl.cnf           configuração das duas CAs e das extensões
│   ├── criar_ca.sh           etapa 2: raiz, intermediária e CRL da raiz
│   ├── emitir_servidor.sh    etapa 3: certificado do servidor e cadeia
│   ├── emitir_cliente.sh     etapa 3: certificado de cliente e .p12
│   ├── gerar_crl.sh          etapa 4: CRL da intermediária
│   └── revogar.sh            revoga um certificado e recarrega o nginx
├── servidor/
│   ├── nginx.conf            TLS 1.3, HSTS, mTLS e publicação da CRL
│   └── docker-compose.yml    nginx + app
├── app/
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
│   ├── static/estilo.css     tema Fluent do catálogo de temas de UI
│   ├── medir_argon2.py       etapa 6: medição dos parâmetros do Argon2id
│   ├── Dockerfile
│   └── .env.example          variáveis que a app precisa, sem valores
├── falhas/
│   ├── falha5_dicionario.py  ataque de dicionário: MD5 x SHA-256 x Argon2id
│   ├── falha6_nonce.py       nonce repetido no AES-GCM
│   └── falha7_token.py       forja de token de sessão
├── caderno/
│   ├── modelo.md             modelo de entrada
│   ├── etapas/               entradas 01 a 08 e saidas/ do etapas.sh
│   └── falhas/               entradas 01 a 07 e saidas/ do falhas.sh
├── scripts/
│   ├── etapas.sh             roda uma etapa, confere a verificação e grava a saída
│   ├── falhas.sh             roda as falhas 5 e 6 e grava a saída
│   ├── limpar.sh             volta o laboratório ao estado inicial
│   └── comum.sh              funções usadas pelos dois scripts
└── docs/                     esta documentação e o enunciado do trabalho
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

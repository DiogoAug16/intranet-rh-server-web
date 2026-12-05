# Servidor Web Seguro e Laboratório de Falhas Controladas: Ficha 05

Trabalho da disciplina de Segurança de Dados, do curso de Engenharia da Computação. Montamos
um servidor web com HTTPS e uma autoridade certificadora (CA) própria. Depois provocamos sete
falhas de propósito, para ver como cada uma aparece, como a detectamos e como a corrigimos.

O cenário é a intranet de RH da RH Vértice, uma empresa fictícia. Os funcionários entram com
usuário e senha e guardam documentos, como holerites. Só o administrador abre a área `/admin`,
e para isso precisa de um certificado digital instalado no navegador. Rodamos tudo num
laboratório isolado, com dados 100% sintéticos.

Escolhemos cada proteção para barrar um ataque específico:

| Proteção | Ataque que ela impede |
|---|---|
| HTTPS só com TLS 1.3 e cifras fortes | Alguém na rede lê ou altera o tráfego |
| CA própria com raiz e intermediária | Um servidor falso se passa pelo site |
| Certificado de cliente (mTLS) no `/admin` | Quem descobre uma senha entra na área administrativa |
| CRL (lista de revogados) | Um certificado vazado ou de um admin desligado continua valendo |
| Argon2id nas senhas | Quem copia o banco descobre as senhas por força bruta |
| Cookie `Secure`/`HttpOnly`/`SameSite` e token com HMAC | Alguém rouba a sessão ou altera o token para virar outro usuário |
| AES-GCM com uma chave por arquivo | Quem copia o disco lê ou altera os documentos sem ser percebido |

## Sumário

- [Ficha 05](#ficha-05)
- [Visão geral do projeto](#visão-geral-do-projeto)
- [Arquitetura](#arquitetura)
- [Estrutura de pastas](#estrutura-de-pastas)
- [Pré-requisitos](#pré-requisitos)
- [Como rodar](#como-rodar)
- [Como usar](#como-usar)
- [Como cada parte funciona](#como-cada-parte-funciona)
- [Verificações de cada etapa](#verificações-de-cada-etapa)
- [Parte 2: falhas controladas](#parte-2-falhas-controladas)
- [Caderno de laboratório](#caderno-de-laboratório)
- [Problemas comuns](#problemas-comuns)
- [Regras do trabalho](#regras-do-trabalho)

## Ficha 05

| Item | Valor |
|---|---|
| Domínio principal | `intranet.rh-vertice.lab` |
| SANs | `intranet.rh-vertice.lab`, `rh.vertice.lab`, `localhost` |
| Validade | Raiz 12 anos · Intermediária 6 anos · Servidor 180 dias · Cliente 60 dias |
| Assinatura | CAs: RSA 4096 · Servidor e cliente: ECDSA P-256 |
| TLS | Somente 1.3 · Curvas X25519, secp256r1 · Suítes `TLS_AES_128_GCM_SHA256`, `TLS_AES_256_GCM_SHA384` |
| Argon2id | ~500 ms · memória máx. 1 GiB · 2 threads |

## Visão geral do projeto

O enunciado divide o trabalho em duas partes. Na Parte 1, cada etapa depende da anterior e só
termina quando a verificação dela passa. A Parte 2 parte da versão estável salva no Git, e
provocamos cada falha numa branch separada.

```mermaid
flowchart LR
    subgraph p1["Parte 1: Construção"]
        e1["1. Ambiente<br/>e ficha"] --> e2["2. CA raiz e<br/>intermediária"]
        e2 --> e3["3. Certificados<br/>servidor e cliente"]
        e3 --> e4["4. CRL"]
        e4 --> e5["5. Servidor<br/>nginx"]
        e5 --> e6["6. Login<br/>Argon2id"]
        e6 --> e7["7. Sessão<br/>HMAC"]
        e7 --> e8["8. Dados em<br/>repouso"]
    end
    e8 --> git["Versão estável<br/>commitada no Git"]
    subgraph p2["Parte 2: Falhas controladas"]
        f["Uma branch por falha:<br/>hipótese → execução → evidência<br/>→ correção → reteste"]
    end
    git --> f
```

## Arquitetura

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

### Caminho de uma requisição no nginx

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

### Cadeia de certificados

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
├── README.md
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
│   ├── app.py                cadastro, login, sessão, upload e download
│   ├── medir_argon2.py       etapa 6: medição dos parâmetros do Argon2id
│   ├── Dockerfile
│   ├── .env.example          variáveis que a app precisa, sem valores
│   └── templates/            páginas HTML (templates Jinja)
├── falhas/
│   ├── README.md             roteiro das 7 falhas
│   ├── falha5_dicionario.py  ataque de dicionário: MD5 x SHA-256 x Argon2id
│   ├── falha6_nonce.py       nonce repetido no AES-GCM
│   └── falha7_token.py       forja de token de sessão
├── caderno/                  registros do laboratório
└── docs/                     enunciado do trabalho
```

Os scripts geram estes arquivos, e o `.gitignore` deixa todos fora do Git:

| Onde | O que fica lá |
|---|---|
| `ca/raiz/` | chave e certificado da raiz, CRL da raiz e banco de certificados emitidos |
| `ca/intermediaria/` | chave e certificado da intermediária, CSR e certificado do servidor, CRL |
| `ca/clientes/` | chave, certificado e `.p12` de cada cliente |
| `servidor/certs/` | o que o nginx lê: chave do servidor, cadeia, CAs, CRLs |
| `app/.env` | `CHAVE_SESSAO` e `CHAVE_MESTRA` |
| `app/dados/` | banco SQLite e documentos cifrados |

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

## Como cada parte funciona

### Etapa 1: ambiente e ficha

Criamos as pastas `ca/`, `servidor/`, `app/` e `caderno/`. O `.gitignore` bloqueia chaves
(`*.key`, `*.p12`), o `.env` e as pastas que os scripts geram, assim nenhuma chave ou senha
entra no Git. Anotamos os parâmetros da ficha neste README e em `caderno/01-ambiente-e-ficha.md`.

### Etapa 2: CA

`ca/criar_ca.sh` cria a raiz e a intermediária com `openssl genpkey`, `req` e `ca`, a partir
das seções de `ca/openssl.cnf`:

- A raiz assina o próprio certificado, com `CA:TRUE` e os usos `keyCertSign` e `cRLSign`.
- A raiz assina a intermediária com `pathlen:0`, que impede a intermediária de criar outras CAs.
- As duas chaves são RSA 4096, cifradas com senha (AES-256).
- Guardamos a chave da raiz em `ca/raiz/`, fora de `servidor/`, então o contêiner do nginx não
  tem acesso a ela.

### Etapa 3: certificados

`ca/emitir_servidor.sh` gera a chave ECDSA P-256 do servidor e uma CSR com os três SANs da
ficha, e a intermediária assina essa CSR com `serverAuth`. O script também monta o
`cadeia.pem` (servidor + intermediária), que o nginx envia no handshake.

`ca/emitir_cliente.sh <nome>` faz o mesmo com `clientAuth`. A chave nasce na máquina do
usuário, e só a CSR vai para a CA. No fim, o script junta chave e certificado num `.p12` com
senha, pronto para importar no navegador.

### Etapa 4: CRL

A intermediária publica uma CRL que vale 7 dias, e a raiz publica uma que vale 180. O
`gerar_crl.sh` copia as duas para `servidor/certs/`:

- `crl.pem`, que o nginx consulta a cada certificado de cliente;
- `crl/*.crl`, servidas por HTTP no endereço que aparece na extensão CRL Distribution Points
  dos certificados.

A CA assina a CRL, então a lista chega íntegra mesmo por HTTP. Escolhemos 7 dias como
meio-termo: quem só baixa a CRL publicada aceita um certificado revogado por no máximo uma
semana, e a CA não precisa assinar uma lista nova todo dia. O nginx consulta o arquivo local,
então nele a revogação vale assim que o servidor recarrega. O relatório traz a justificativa
completa desse intervalo.

### Etapa 5: servidor web

O `servidor/nginx.conf` aplica a ficha:

- `ssl_protocols TLSv1.3` aceita só TLS 1.3.
- `ssl_ecdh_curve X25519:prime256v1` define as curvas (`prime256v1` é o nome que o OpenSSL dá
  à secp256r1).
- `ssl_conf_command Ciphersuites` limita as suítes às duas AES-GCM.
- O cabeçalho `Strict-Transport-Security` (HSTS) faz o navegador usar HTTPS nas visitas
  seguintes, mesmo quando alguém digita `http://`.
- `ssl_verify_client optional` com `ssl_crl` pede o certificado de cliente e confere a CRL. O
  bloco `location /admin` devolve 403 para quem chega sem certificado válido.
- As chaves entram no contêiner por um volume somente leitura (`:ro`).
- `client_max_body_size 10m` libera uploads de até 10 MiB, o mesmo limite da app. Sem essa
  linha, o nginx recusaria qualquer arquivo acima de 1 MiB.

O nginx repassa para a app o `Host` e o protocolo originais (`X-Forwarded-Proto`). Com eles, o
`url_for` do FastAPI monta os links como `https://intranet.rh-vertice.lab/...`, e não com o
endereço interno do contêiner. O uvicorn só aceita esses cabeçalhos por causa da opção
`--forwarded-allow-ips` no `Dockerfile`.

O nginx também repassa para a app o DN do certificado, no cabeçalho `X-Cliente-DN`. Nas outras rotas,
o nginx apaga esse cabeçalho, e assim ninguém consegue forjar um DN.

### Etapa 6: login com Argon2id

O Argon2id gasta tempo e memória de propósito. Cada tentativa de senha fica cara, e um atacante
com o banco vazado testa poucas senhas por segundo.

- `app/medir_argon2.py` mede 20 execuções de cada combinação de `t` (iterações), `m` (memória,
  até 1 GiB) e `p` (até 2 threads) e aponta a mais próxima de 500 ms.
- Os valores atuais (`t=4`, `m=512 MiB`, `p=2`) deram cerca de 500 ms no contêiner, num Apple
  M4. Em outra máquina, rode a medição de novo.
- A biblioteca `argon2-cffi` sorteia um salt para cada senha e grava os parâmetros no próprio
  hash (`$argon2id$v=19$m=524288,t=4,p=2$<salt>$<hash>`). Por isso a mesma senha gera hashes
  diferentes.
- Um login com usuário inexistente também passa pelo Argon2id, e o tempo de resposta não
  entrega quais usuários existem.

```mermaid
sequenceDiagram
    actor U as Usuário
    participant N as nginx
    participant A as App FastAPI
    participant B as SQLite

    U->>N: POST /login com usuário e senha, dentro do TLS
    N->>A: repassa a requisição
    A->>B: busca o hash do usuário
    B-->>A: hash com salt e parâmetros
    A->>A: Argon2id confere a senha (~500 ms)
    alt senha correta
        A->>A: monta o token (usuário + expiração) e assina com HMAC-SHA-256
        A-->>U: 303 + cookie sessao (Secure, HttpOnly, SameSite=Strict, 30 min)
    else senha errada ou usuário inexistente
        A-->>U: 401, no mesmo tempo
    end
    U->>N: próximas páginas levam o cookie
    N->>A: repassa
    A->>A: recalcula o HMAC, compara com compare_digest e confere a expiração
```

### Etapa 7: sessão

- O token é `base64(JSON com usuário e expiração) + "." + HMAC-SHA-256`. A chave do HMAC vem
  da variável de ambiente `CHAVE_SESSAO`.
- Se alguém mudar um caractere do token, o HMAC recalculado não bate e a app trata a pessoa
  como deslogada.
- Comparamos as assinaturas com `hmac.compare_digest`, que leva o mesmo tempo acertando ou
  errando. Uma comparação comum para no primeiro byte diferente, e um atacante que mede o tempo
  de resposta descobriria a assinatura byte a byte.
- O cookie sai com `Secure` (só por HTTPS), `HttpOnly` (o JavaScript não lê), `SameSite=Strict`
  (não vai em requisições de outros sites) e expira em 30 minutos.

### Etapa 8: dados em repouso

Cada arquivo ganha uma chave própria de 256 bits, a DEK. A app cifra o arquivo com a DEK e
cifra a DEK com a chave mestra (`CHAVE_MESTRA`, no `.env`). Quem copiar o disco sem a chave
mestra não consegue ler os documentos.

```mermaid
flowchart TD
    subgraph up["Upload"]
        u1["Recebe o arquivo"] --> u2["Gera uma DEK aleatória<br/>de 256 bits"]
        u2 --> u3["Cifra o arquivo com AES-GCM<br/>e um nonce novo de 12 bytes"]
        u3 --> u4["Cifra a DEK com a CHAVE_MESTRA<br/>(AES-GCM, outro nonce)"]
        u4 --> u5["Grava tudo num arquivo .bin"]
    end
    subgraph dl["Download"]
        d1["Lê o .bin"] --> d2["Decifra a DEK e o arquivo"]
        d2 --> d3{"As tags do GCM<br/>conferem?"}
        d3 -- sim --> d4["Entrega o arquivo"]
        d3 -- não --> d5["Bloqueia o download (500)<br/>sem enviar nenhum byte"]
    end
```

Formato do `.bin` no disco:

| Parte | Tamanho |
|---|---|
| Nonce da DEK | 12 bytes |
| DEK cifrada + tag | 48 bytes |
| Nonce do arquivo | 12 bytes |
| Arquivo cifrado + tag | tamanho do arquivo + 16 bytes |

O `decrypt` do AES-GCM confere a tag antes de devolver qualquer byte. Um bit alterado no disco
já faz a tag falhar, e a app bloqueia o download.

## Verificações de cada etapa

Uma etapa só termina quando a verificação dela passa. Rode os comandos a partir da raiz do
repositório.

```bash
# Etapa 1: nenhuma chave no repositório
git status

# Etapa 2: extensões da intermediária e cadeia
openssl x509 -in ca/intermediaria/intermediaria.crt -noout -text
openssl verify -CAfile ca/raiz/raiz.crt ca/intermediaria/intermediaria.crt

# Etapa 3: cadeia do servidor e SANs
openssl verify -CAfile ca/raiz/raiz.crt -untrusted ca/intermediaria/intermediaria.crt ca/intermediaria/servidor.crt
openssl x509 -in ca/intermediaria/servidor.crt -noout -ext subjectAltName

# Etapa 4: CRL com um certificado descartável revogado
./ca/emitir_cliente.sh descartavel && ./ca/revogar.sh clientes/descartavel.crt
openssl crl -in ca/intermediaria/crl.pem -noout -text

# Etapa 5: só TLS 1.3
openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt -brief </dev/null
openssl s_client -connect intranet.rh-vertice.lab:443 -tls1_2 </dev/null   # tem que falhar
testssl.sh https://intranet.rh-vertice.lab

# Etapa 6: medir o Argon2id dentro do contêiner, onde o login roda
cd servidor && docker compose run --rm app python medir_argon2.py
```

Na etapa 6, coloque os valores escolhidos em `app/app.py` (`PasswordHasher(...)`) e reconstrua
a app com `docker compose up -d --build`. Anote no caderno a tabela, a CPU, a RAM e a memória
liberada para o Docker. Cada login usa os parâmetros gravados no hash do usuário, então quem se
cadastrou antes da troca mantém o tempo antigo. Para medir os valores novos, cadastre um
usuário novo.

Verificamos as etapas 7 e 8 no navegador e no disco:

- Etapa 7: nas ferramentas de desenvolvedor (aba Armazenamento no Firefox, Aplicação no
  Chrome), o cookie `sessao` mostra `Secure`, `HttpOnly` e `SameSite`. Um token alterado com
  `falhas/falha7_token.py` volta para a tela de login.
- Etapa 8: `xxd app/dados/arquivos/<usuário>/<arquivo>.bin | head` mostra só bytes ilegíveis.
  Mude um byte do `.bin` e o download falha.

## Parte 2: falhas controladas

O roteiro completo, com os comandos de cada falha, fica em [`falhas/README.md`](falhas/README.md).
Provocamos cada falha numa branch própria, no ciclo hipótese → execução → evidência → correção
→ reteste.

| # | Falha | Como injetar | Evidência esperada |
|---|---|---|---|
| 1 | Certificado vencido ou SAN errado | Emitir com datas passadas ou com outro domínio | curl, navegador e `s_client` recusam, cada um com sua mensagem |
| 2 | Intermediária sem pathLen e keyUsage | Criar outra intermediária sem restrições | `openssl verify` aceita e `-x509_strict` recusa; navegadores divergem |
| 3 | Certificado de cliente revogado | `./ca/revogar.sh clientes/admin.crt` | `/admin` recusado; medimos o tempo até a rejeição |
| 4 | TLS antigo e suítes CBC | Liberar TLS 1.0 a 1.2 no `nginx.conf` | `testssl.sh` mostra os protocolos antigos; a correção volta ao 1.3 |
| 5 | Senhas em MD5 e SHA-256 sem sal | `falhas/falha5_dicionario.py` | Milhões de tentativas por segundo contra poucas no Argon2id |
| 6 | Nonce repetido no AES-GCM | `falhas/falha6_nonce.py` | XOR dos cifrados = XOR dos textos; a segunda mensagem sai sem a chave |
| 7 | Cookie e token desprotegidos | Tirar `Secure`/`HttpOnly`, servir por HTTP, token sem HMAC | Cookie visível no Wireshark; token forjado aceito sem HMAC |

## Caderno de laboratório

A pasta `caderno/` guarda um arquivo Markdown por etapa ou falha, em ordem cronológica. É a
nossa principal evidência de que executamos tudo nas próprias máquinas, e o professor consulta
o caderno na arguição. Para cada entrada nova, copie `caderno/modelo.md`. Cada entrada traz:

- etapa, data, hora e autor;
- a hipótese, escrita antes de executar;
- os comandos exatos;
- a evidência (saída do terminal ou captura de tela);
- a conclusão: a hipótese se confirmou, e por quê;
- nas falhas, a correção e o reteste.

Mascare chaves privadas e senhas em qualquer saída colada no caderno.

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

## Regras do trabalho

- Não criamos algoritmo criptográfico próprio. Usamos OpenSSL, `cryptography`, `argon2-cffi` e
  `hmac`/`hashlib` da biblioteca padrão.
- O servidor aceita só TLS 1.3, exceto durante a falha 4.
- Provocamos as falhas apenas no ambiente da equipe.
- Nenhum segredo vai para o repositório e nenhum dado é real. As chaves do projeto não saem do
  laboratório.
- Declaramos no relatório o uso de IA, com os principais prompts e uma análise crítica de onde
  ela errou. As evidências vêm de comandos que rodamos nas nossas máquinas.

Referências: Ristić, *Bulletproof TLS and PKI* · Aumasson, *Serious Cryptography* ·
RFC 5280, 8446 e 9106 · Mozilla Server Side TLS · NIST SP 800-52 Rev. 2.

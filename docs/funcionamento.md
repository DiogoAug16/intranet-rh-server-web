# Como cada parte funciona

Uma seção por etapa da Parte 1 do enunciado: o que fizemos, em qual arquivo e por quê.

## Etapa 1: ambiente e ficha

Criamos as pastas `ca/`, `servidor/`, `app/` e `caderno/`. O `.gitignore` bloqueia chaves
(`*.key`, `*.p12`), o `.env` e as pastas que os scripts geram, assim nenhuma chave ou senha
entra no Git. Anotamos os parâmetros da ficha no README e em `caderno/etapas/01-ambiente-e-ficha.md`.

## Etapa 2: CA

`ca/criar_ca.sh` cria a raiz e a intermediária com `openssl genpkey`, `req` e `ca`, a partir
das seções de `ca/openssl.cnf`:

- A raiz assina o próprio certificado, com `CA:TRUE` e os usos `keyCertSign` e `cRLSign`.
- A raiz assina a intermediária com `pathlen:0`, que impede a intermediária de criar outras CAs.
- As duas chaves são RSA 4096, cifradas com senha (AES-256).
- Guardamos a chave da raiz em `ca/raiz/`, fora de `servidor/`, então o contêiner do nginx não
  tem acesso a ela.

## Etapa 3: certificados

`ca/emitir_servidor.sh` gera a chave ECDSA P-256 do servidor e uma CSR com os três SANs da
ficha, e a intermediária assina essa CSR com `serverAuth`. O script também monta o
`cadeia.pem` (servidor + intermediária), que o nginx envia no handshake.

`ca/emitir_cliente.sh <nome>` faz o mesmo com `clientAuth`. A chave nasce na máquina do
usuário, e só a CSR vai para a CA. No fim, o script junta chave e certificado num `.p12` com
senha, pronto para importar no navegador.

## Etapa 4: CRL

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

## Etapa 5: servidor web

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

## Etapa 6: login com Argon2id

O Argon2id gasta tempo e memória de propósito. Cada tentativa de senha fica cara, e um atacante
com o banco vazado testa poucas senhas por segundo.

- `app/medir_argon2.py` mede 20 execuções de cada combinação de `t` (iterações), `m` (memória,
  até 1 GiB) e `p` (até 2 threads) e aponta a mais próxima de 500 ms.
- Os valores atuais ficam em `app/seguranca/senhas.py`: `t=1`, `m=1 GiB` e `p=1` deram 497 ms
  no contêiner, num Apple M4. Em outra máquina, rode a medição de novo.
- A biblioteca `argon2-cffi` sorteia um salt para cada senha e grava os parâmetros no próprio
  hash (`$argon2id$v=19$m=1048576,t=1,p=1$<salt>$<hash>`). Por isso a mesma senha gera hashes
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

## Etapa 7: sessão

O token fica em `app/seguranca/sessao.py`, e o login define o cookie em `app/rotas/contas.py`.

- O token é `base64(JSON com usuário e expiração) + "." + HMAC-SHA-256`. A chave do HMAC vem
  da variável de ambiente `CHAVE_SESSAO`.
- Se alguém mudar um caractere do token, o HMAC recalculado não bate e a app trata a pessoa
  como deslogada.
- Comparamos as assinaturas com `hmac.compare_digest`, que leva o mesmo tempo acertando ou
  errando. Uma comparação comum para no primeiro byte diferente, e um atacante que mede o tempo
  de resposta descobriria a assinatura byte a byte.
- O cookie sai com `Secure` (só por HTTPS), `HttpOnly` (o JavaScript não lê), `SameSite=Strict`
  (não vai em requisições de outros sites) e expira em 30 minutos.

## Etapa 8: dados em repouso

Cada arquivo ganha uma chave própria de 256 bits, a DEK. Em `app/seguranca/cifragem.py`, a app cifra o arquivo com a DEK e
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

## Verificações à mão

Uma etapa só termina quando a verificação dela passa. O `./scripts/etapas.sh N` roda a etapa e
confere a verificação sozinho; os comandos abaixo servem para conferir à mão. Rode a partir da
raiz do repositório.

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

Na etapa 6, coloque os valores escolhidos em `app/seguranca/senhas.py` (`PasswordHasher(...)`) e reconstrua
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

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

### Como a CA assina um certificado

Um certificado X.509 tem três partes: o bloco TBS (*to be signed*, com número de série, emissor,
titular, validade, chave pública e extensões), o algoritmo de assinatura e a assinatura. A CA
calcula o SHA-256 do TBS e assina esse hash com a chave privada dela. Quem valida refaz o hash e
confere a assinatura com a chave pública da CA. Se um byte do TBS mudar, o hash muda e a
assinatura para de conferir.

Com RSA, sendo $d$ a chave privada da CA e $(n, e)$ a pública, a assinatura e a verificação são:

$$
h = \mathrm{SHA\text{-}256}(\mathrm{TBS})
\qquad
s = \mathrm{pad}(h)^{d} \bmod n
\qquad
s^{e} \bmod n \stackrel{?}{=} \mathrm{pad}(h)
$$

O $\mathrm{pad}$ é o preenchimento PKCS#1 v1.5, que põe na frente do hash o identificador do
algoritmo (`sha256`) e completa o valor até o tamanho de $n$.

Dá para refazer essa conta à mão com o certificado do servidor. O `asn1parse` separa o TBS e a
assinatura, e o `pkeyutl -verifyrecover` calcula $s^{e} \bmod n$ com a chave pública da
intermediária. O resultado traz o mesmo SHA-256 que o `dgst` calcula sobre o TBS:

```bash
cd ca
openssl x509 -in intermediaria/intermediaria.crt -noout -pubkey > /tmp/inter_pub.pem
openssl asn1parse -in intermediaria/servidor.crt -strparse 4 -out /tmp/tbs.der -noout
openssl asn1parse -in intermediaria/servidor.crt | tail -1    # o número antes de ":" é o offset da assinatura
openssl asn1parse -in intermediaria/servidor.crt -strparse 555 -out /tmp/assinatura.bin -noout   # 555 no nosso certificado

openssl dgst -sha256 /tmp/tbs.der
openssl pkeyutl -verifyrecover -pubin -inkey /tmp/inter_pub.pem -in /tmp/assinatura.bin | openssl asn1parse -inform DER
openssl dgst -sha256 -verify /tmp/inter_pub.pem -signature /tmp/assinatura.bin /tmp/tbs.der
```

Na nossa execução, a assinatura tem 512 bytes (os 4096 bits de $n$), e os dois hashes batem. Os
trechos da saída:

```text
SHA2-256(/tmp/tbs.der)= a9f21289ec76f47a84dbd51ece3cbf6b61e4c92da741a43e08c625463465f5bc
    4:d=2  hl=2 l=   9 prim: OBJECT            :sha256
   17:d=1  hl=2 l=  32 prim: OCTET STRING      [HEX DUMP]:A9F21289EC76F47A84DBD51ECE3CBF6B61E4C92DA741A43E08C625463465F5BC
Verified OK
```

O `openssl verify` faz essas mesmas contas para cada elo da cadeia.

As duas CAs usam RSA, então tudo o que elas emitem sai com `sha256WithRSAEncryption`. Isso vale
também para o certificado do servidor, que carrega uma chave ECDSA P-256: o algoritmo de
assinatura diz qual chave assinou, e o campo da chave pública diz qual chave o certificado
carrega. A saída da etapa 3 mostra os dois lado a lado.

### Por que RSA 4096

A segurança do RSA depende da fatoração. A CA gera as chaves em quatro passos:

$$
\begin{aligned}
n &= p \cdot q && p \text{ e } q \text{ primos secretos} \\
\varphi(n) &= (p-1)(q-1) && \text{quantos inteiros de 1 a } n \text{ são coprimos com } n \\
e &: \ \mathrm{mdc}\big(e, \varphi(n)\big) = 1 && \text{nas nossas CAs, } e = 65537 \\
d &\equiv e^{-1} \pmod{\varphi(n)} && \text{o inverso modular de } e
\end{aligned}
$$

A chave pública é $(n, e)$ e a privada é $d$. A CA assina elevando o hash (com padding) a $d$, e
quem verifica eleva o resultado a $e$. A conta volta ao valor de partida por causa do Teorema de
Euler: se $\mathrm{mdc}(m, n) = 1$, então $m^{\varphi(n)} \equiv 1 \pmod{n}$. Como $d$ é o inverso
de $e$, existe um inteiro $k$ com $e \cdot d = 1 + k\,\varphi(n)$, e então:

$$
\big(m^{d}\big)^{e} = m^{1 + k\,\varphi(n)} = m \cdot \big(m^{\varphi(n)}\big)^{k} \equiv m \cdot 1^{k} \equiv m \pmod{n}
$$

Quando $m$ é múltiplo de $p$ ou de $q$, a igualdade continua valendo pelo Teorema Chinês do Resto.

Achar $d$ exige $\varphi(n)$, e achar $\varphi(n)$ equivale a fatorar $n$: quem conhece $n$ e
$\varphi(n)$ obtém $p$ e $q$ como raízes de $x^{2} - \big(n - \varphi(n) + 1\big)x + n = 0$. O
módulo das nossas CAs tem 4096 bits, cerca de 1233 dígitos decimais, e nenhum algoritmo conhecido
fatora um número desse tamanho em tempo útil.

Com primos pequenos, a conta cabe em poucas linhas de Python:

```python
p, q = 61, 53
n, phi = p * q, (p - 1) * (q - 1)   # 3233 e 3120
e = 17
d = pow(e, -1, phi)                 # 2753, inverso de e módulo φ(n)
c = pow(65, e, n)                   # cifra 65 e dá 2790
print(pow(c, d, n))                 # decifra e volta a 65
```

Na nossa raiz, `openssl x509 -in ca/raiz/raiz.crt -noout -text` mostra a parte pública: o módulo
`n`, com 4096 bits, e `Exponent: 65537`. Os primos e o `d` ficam só em `raiz.key`, cifrada com
senha.

O expoente $e = 65537 = 2^{16} + 1$ deixa a verificação barata. A exponenciação rápida reduz
módulo $n$ a cada multiplicação, em vez de calcular a potência inteira, usando
$(a \cdot b) \bmod n = \big[(a \bmod n)(b \bmod n)\big] \bmod n$. Com esse $e$, verificar custa 16
quadrados e uma multiplicação. Assinar é bem mais caro, porque $d$ tem cerca de 4096 bits, e por
isso a raiz assina poucas vezes: a intermediária e as CRLs dela.

## Etapa 3: certificados

`ca/emitir_servidor.sh` gera a chave ECDSA P-256 do servidor e uma CSR com os três SANs da
ficha, e a intermediária assina essa CSR com `serverAuth`. O script também monta o
`cadeia.pem` (servidor + intermediária), que o nginx envia no handshake.

`ca/emitir_cliente.sh <nome>` faz o mesmo com `clientAuth`. Numa empresa, o usuário geraria a
chave e a CSR no próprio computador e mandaria só a CSR para a CA, e a chave nunca sairia de lá.
No laboratório, usuário e CA são o mesmo computador, então o script simula essa separação: primeiro
gera a chave e a CSR em `ca/clientes/`, no papel do usuário, e a CA só lê a CSR para assinar. No
fim, o script junta chave e certificado num `.p12` com senha, pronto para importar no navegador.

Os arquivos usam três formatos. Chaves, certificados e a cadeia ficam em PEM, que é o binário DER
em Base64 entre as linhas `-----BEGIN` e `-----END`. As CRLs servidas por HTTP vão em DER. O
`.p12` (PKCS#12) junta chave privada, certificado e intermediária num arquivo só, protegido por
senha.

### O que o cliente confere

O cliente monta o caminho do certificado recebido até uma raiz em que confia. Ele liga cada
certificado ao de cima pelo Issuer, que tem de ser igual ao Subject do emissor, e pelo Authority
Key Identifier, que tem de ser igual ao Subject Key Identifier do emissor. A raiz não vem no
`cadeia.pem`: o cliente já a tem no repositório de confiança (o navegador, ou o `-CAfile` do
OpenSSL), e ela é a âncora da cadeia.

Depois, o cliente confere cada certificado:

| Critério | O que o cliente confere | Onde fica no projeto |
|---|---|---|
| Assinatura | O emissor assinou o TBS | `openssl ca` com `default_md = sha256` |
| Cadeia | O caminho termina numa raiz confiável | `cadeia.pem` e a raiz instalada no cliente |
| Validade | A data atual está entre Not Before e Not After | `-days 180` no servidor e `60` no cliente (falha 1) |
| Nome | O nome acessado está nos SANs | `subjectAltName` da CSR (falha 1) |
| Revogação | O número de série não está na CRL | Etapa 4; o nginx confere nos certificados de cliente |
| Finalidade | `keyUsage` e `extendedKeyUsage` permitem o uso | `ext_servidor` e `ext_cliente` em `openssl.cnf` |
| Restrições | `basicConstraints` e `pathlen` | `ext_intermediaria` (falha 2) |

O certificado é público, e qualquer um pode copiá-lo. Por isso, no handshake, o servidor assina
as mensagens trocadas até ali com a `servidor.key` (mensagem CertificateVerify), e o cliente
confere essa assinatura com a chave pública do certificado. No `/admin`, o navegador faz a mesma
prova com a chave do `admin.p12`.

## Etapa 4: CRL

A intermediária publica uma CRL que vale 7 dias, e a raiz publica uma que vale 180. O
`gerar_crl.sh` copia as duas para `servidor/certs/`:

- `crl.pem`, que o nginx consulta a cada certificado de cliente;
- `crl/*.crl`, servidas por HTTP no endereço que aparece na extensão CRL Distribution Points
  dos certificados.

A CA assina a CRL, então a lista chega íntegra mesmo por HTTP. Escolhemos 7 dias como
meio-termo: quem só baixa a CRL publicada aceita um certificado revogado por no máximo uma
semana, e a CA não precisa assinar uma lista nova todo dia. O nginx consulta o arquivo local,
então nele a revogação vale assim que o servidor recarrega. A entrada da etapa 4 no caderno
([`04-crl.md`](../caderno/etapas/04-crl.md)) traz a justificativa completa desse intervalo.

A CRL é uma lista periódica: o cliente baixa a lista inteira e procura o número de série. A
alternativa é o OCSP, em que o cliente pergunta a um serviço da CA sobre um certificado e recebe
`GOOD`, `REVOKED` ou `UNKNOWN`. Ficamos com a CRL porque o nginx lê o arquivo do disco e não
precisamos manter mais um serviço no ar.

As assinaturas feitas com uma chave vazada continuam válidas na matemática até o vencimento do
certificado. Antes disso, só a revogação faz o cliente recusá-lo.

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
- `server_tokens off` tira a versão do nginx das respostas e das páginas de erro.
- A app roda no contêiner como um usuário sem privilégios (UID 1000), e o `.dockerignore` deixa
  fora da imagem tudo que não é código: chaves, `app/.env` e `app/dados`. Os dois contêineres
  voltam sozinhos se caírem (`restart: unless-stopped`).
- `client_max_body_size 10m` libera uploads de até 10 MiB, o mesmo limite da app. Sem essa
  linha, o nginx recusaria qualquer arquivo acima de 1 MiB.

O handshake do TLS 1.3 leva uma ida e volta (1-RTT):

```mermaid
sequenceDiagram
    participant C as Navegador
    participant S as nginx

    C->>S: ClientHello: TLS 1.3, suítes e key_share X25519
    S->>C: ServerHello: suíte escolhida e key_share do servidor
    Note over C,S: Os dois calculam o mesmo segredo (ECDHE) e derivam as chaves com HKDF.<br/>Daqui em diante, o handshake segue cifrado.
    S->>C: CertificateRequest (por causa do ssl_verify_client)
    S->>C: Certificate (cadeia.pem) e CertificateVerify (assinado com servidor.key)
    S->>C: Finished
    C->>S: Certificate (vazio sem o admin.p12)<br/>e CertificateVerify, só se mandou certificado
    C->>S: Finished
    C->>S: Requisição HTTP, cifrada com AES-GCM
```

No handshake, a curva (X25519 ou secp256r1) faz a troca de chaves, a chave ECDSA P-256 do
certificado assina o CertificateVerify e a suíte AES-GCM cifra os dados. O par de chaves da troca
é efêmero, novo a cada conexão: quem roubar a `servidor.key` depois não decifra o tráfego gravado
antes (sigilo futuro).

O nginx repassa para a app o `Host` e o protocolo originais (`X-Forwarded-Proto`). Com eles, o
`url_for` do FastAPI monta os links como `https://intranet.rh-vertice.lab/...`, e não com o
endereço interno do contêiner. O uvicorn só aceita esses cabeçalhos por causa da opção
`--forwarded-allow-ips` no `Dockerfile`.

O nginx também repassa para a app o DN do certificado, no cabeçalho `X-Cliente-DN`. Nas outras rotas,
o nginx apaga esse cabeçalho, e assim ninguém consegue forjar um DN.

## Etapa 6: login com Argon2id

O Argon2id gasta tempo e memória de propósito. Cada tentativa de senha fica cara, e um atacante
com o banco vazado testa poucas senhas por segundo.

- `app/medir_argon2.py` mede 20 execuções de cada uma das 24 combinações de `t` (1 a 4
  iterações), `m` (256 MiB, 512 MiB e 1 GiB) e `p` (1 ou 2 threads) e aponta a mais próxima de
  500 ms.
- Os valores atuais ficam em `app/seguranca/senhas.py`: `t=4`, `m=512 MiB` e `p=2` deram 486 ms
  no contêiner, num Apple M4. As outras duas mais próximas, `t=1`, `m=1 GiB` e `p=1` (487 ms) e
  `t=2`, `m=1 GiB` e `p=2` (518 ms), fazem o mesmo trabalho e trocam de posição entre medições;
  ficamos com a que usa metade da memória. Em outra máquina, rode a medição de novo.
- A biblioteca `argon2-cffi` sorteia um salt para cada senha e grava os parâmetros no próprio
  hash (`$argon2id$v=19$m=524288,t=4,p=2$<salt>$<hash>`, com `m` em KiB). Por causa do salt, a
  mesma senha gera hashes diferentes.
- Um login com usuário inexistente também passa pelo Argon2id, e o tempo de resposta não
  entrega quais usuários existem.
- A app calcula um hash por vez. Com 1 GiB por hash, quatro logins simultâneos já esgotavam
  a memória do Docker e derrubavam a app. Com a fila, o quarto login espera os outros três
  (cerca de 2 s) e a app continua no ar.
- Quando os parâmetros mudam, o hash de cada usuário é refeito com os valores novos no primeiro
  login bem-sucedido dele (`check_needs_rehash` do `argon2-cffi`).

As três primeiras colocadas trocam de posição porque fazem o mesmo trabalho: o tempo do Argon2id
acompanha as passadas pela memória divididas entre as threads, e `t × m ÷ p` dá 1024 MiB nas três.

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
  da variável de ambiente `CHAVE_SESSAO`. O Base64 não cifra nada: quem tem o cookie lê o usuário
  e a expiração. O HMAC garante só que ninguém altera esses dados sem a chave.
- Se alguém mudar um caractere do token, o HMAC recalculado não bate e a app trata a pessoa
  como deslogada.
- Comparamos as assinaturas com `hmac.compare_digest`, que leva o mesmo tempo acertando ou
  errando. Uma comparação comum para no primeiro byte diferente, e um atacante que mede o tempo
  de resposta descobriria a assinatura byte a byte.
- O cookie sai com `Secure` (só por HTTPS), `HttpOnly` (o JavaScript não lê), `SameSite=Strict`
  (não vai em requisições de outros sites) e expira em 30 minutos.
- O "Sair" apaga o cookie do navegador, mas o token continua válido até expirar, porque o
  servidor não guarda uma lista de sessões. Quem copiou o token antes do "Sair" ainda entra por
  até 30 minutos. É o limite de um token sem estado; fechar essa brecha exigiria guardar as
  sessões no banco.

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
        d3 -- não --> d5["Página de erro (500)<br/>sem nenhum byte do arquivo"]
    end
```

Formato do `.bin` no disco:

| Parte | Tamanho |
|---|---|
| Nonce da DEK | 12 bytes |
| DEK cifrada + tag | 48 bytes |
| Nonce do arquivo | 12 bytes |
| Arquivo cifrado + tag | tamanho do arquivo + 16 bytes |

O `.bin` tem sempre 88 bytes a mais que o arquivo original.

O GCM cifra em modo contador: a partir da chave e do nonce, gera um fluxo de chave e faz o XOR dele
com o arquivo. A tag de 16 bytes é calculada sobre o texto cifrado, e o `decrypt` a confere antes
de devolver qualquer byte. Um bit alterado no disco já faz a tag falhar, e a app bloqueia o
download.

O nonce não pode se repetir com a mesma chave, porque o fluxo de chave sairia igual e o XOR de dois
cifrados revelaria o XOR dos textos (falha 6). Cada DEK cifra um único arquivo, e a chave mestra
usa um nonce aleatório de 12 bytes a cada upload.

## Verificações à mão

Uma etapa só termina quando a verificação dela passa. O `./scripts/etapas.sh N` roda a etapa e
confere a verificação sozinho, item a item; a lista do que ele confere está em
[`scripts.md`](scripts.md#o-que-a-verificação-de-cada-etapa-confere). Os comandos abaixo servem
para conferir à mão. Rode a partir da raiz do repositório.

```bash
# Etapa 1: nenhuma chave no repositório
git status

# Etapa 2: extensões da intermediária e cadeia
openssl x509 -in ca/intermediaria/intermediaria.crt -noout -text
openssl verify -CAfile ca/raiz/raiz.crt ca/intermediaria/intermediaria.crt

# Etapa 3: cadeia do servidor, SANs e chave que bate com o certificado
openssl verify -show_chain -CAfile ca/raiz/raiz.crt -untrusted ca/intermediaria/intermediaria.crt ca/intermediaria/servidor.crt
openssl x509 -in ca/intermediaria/servidor.crt -noout -ext subjectAltName,basicConstraints,keyUsage
diff <(openssl pkey -in servidor/certs/servidor.key -pubout) \
     <(openssl x509 -in ca/intermediaria/servidor.crt -noout -pubkey) && echo "chave confere"
openssl pkcs12 -in ca/clientes/admin.p12 -info -noout

# Etapa 4: CRL com um certificado descartável revogado
./ca/emitir_cliente.sh descartavel && ./ca/revogar.sh clientes/descartavel.crt
openssl crl -in ca/intermediaria/crl.pem -noout -text

# Etapa 5: só TLS 1.3
openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt -brief </dev/null
openssl s_client -connect intranet.rh-vertice.lab:443 -servername intranet.rh-vertice.lab \
  -CAfile ca/raiz/raiz.crt -showcerts -verify_return_error </dev/null   # cadeia enviada pelo nginx
openssl s_client -connect intranet.rh-vertice.lab:443 -tls1_2 </dev/null   # tem que falhar
testssl.sh https://intranet.rh-vertice.lab

# Etapa 6: medir o Argon2id dentro do contêiner, onde o login roda
docker compose run --rm app python medir_argon2.py
```

No `verify`, o `-untrusted` entrega a intermediária só como ponte: o OpenSSL a usa para montar o
caminho, mas a confiança vem do `-CAfile`. O `-show_chain` imprime o caminho montado, do servidor
até a raiz. No `s_client`, o `-verify_return_error` encerra a conexão quando a validação falha; sem
ele, o `s_client` mostra o erro e continua conectado.

Na etapa 6, os valores escolhidos vão em `PasswordHasher(...)`, no `app/seguranca/senhas.py`, e a
app precisa ser reconstruída com `docker compose up -d --build`. Um usuário cadastrado antes da troca refaz o hash no primeiro login
depois dela, e esse login leva o tempo antigo mais o novo; a partir do segundo, vale só o novo.
Para medir direto, cadastre um usuário novo.

Verificamos as etapas 7 e 8 no navegador e no disco:

- Etapa 7: nas ferramentas de desenvolvedor do navegador (aba Armazenamento ou Aplicativo), o
  cookie `sessao` mostra `Secure`, `HttpOnly` e `SameSite`. Um token alterado com
  `falhas/falha7_token.py` volta para a tela de login.
- Etapa 8: `xxd app/dados/arquivos/<usuário>/<arquivo>.bin | head` mostra só bytes ilegíveis.
  Mude um byte do `.bin` e o download falha.

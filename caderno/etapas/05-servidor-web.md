# Etapa 5: servidor web

- Data e hora: 05/12/2026, 00:37
- Autor(es): Diogo Augusto e Lucas Ribeiro

## Objetivo

Servir o site por HTTPS aceitando exatamente o que a ficha permite e proteger a área
administrativa com mTLS.

## Parâmetros da ficha

- Somente TLS 1.3.
- Curvas: X25519, secp256r1.
- Suítes: TLS_AES_128_GCM_SHA256, TLS_AES_256_GCM_SHA384.

## O que a verificação precisa mostrar

- `s_client` mostrando TLS 1.3.
- `-tls1_2` recusado.
- `testssl.sh` sem desvios da ficha.

## Hipótese

Esperamos que o `s_client` negocie TLS 1.3 com uma das duas suítes AES-GCM e com o grupo
X25519. Os testes com TLS 1.2, com a curva secp384r1 e com a suíte ChaCha20 devem falhar no
handshake, porque nenhum deles está na ficha. O HTTP deve responder 301 para HTTPS, a resposta
HTTPS deve trazer o cabeçalho HSTS, e o `/admin` deve dar 403 sem certificado de cliente e mostrar
a página com o certificado do admin. O `touch` dentro do contêiner deve falhar com
`Read-only file system`.

## Comandos

Para rodar a etapa, conferir a verificação e gravar a saída em `caderno/etapas/saidas/`:
`./scripts/etapas.sh 5`.

Rode a partir da raiz do repositório.

```bash
# Nomes da ficha e chaves da app
echo "127.0.0.1 intranet.rh-vertice.lab rh.vertice.lab" | sudo tee -a /etc/hosts
printf "CHAVE_SESSAO=%s\nCHAVE_MESTRA=%s\n" $(openssl rand -hex 32) $(openssl rand -hex 32) > app/.env

docker compose -f servidor/docker-compose.yml up -d --build

# TLS 1.3 com curva e suíte da ficha
openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt -brief </dev/null

# Fora da ficha: os três têm que falhar
openssl s_client -connect intranet.rh-vertice.lab:443 -tls1_2 </dev/null
openssl s_client -connect intranet.rh-vertice.lab:443 -groups secp384r1 </dev/null
openssl s_client -connect intranet.rh-vertice.lab:443 -ciphersuites TLS_CHACHA20_POLY1305_SHA256 </dev/null

# HSTS e redirecionamento do HTTP
curl -sI --cacert ca/raiz/raiz.crt https://intranet.rh-vertice.lab/ | grep -i strict-transport
curl -sI http://intranet.rh-vertice.lab/ | head -1

# CRL da etapa 4 publicada por HTTP
curl -s http://intranet.rh-vertice.lab/crl/intermediaria.crl | openssl crl -inform DER -noout -issuer -lastupdate -nextupdate

# mTLS no /admin: sem certificado e com o certificado do admin
curl -s -o /dev/null -w "%{http_code}\n" --cacert ca/raiz/raiz.crt https://intranet.rh-vertice.lab/admin
curl -s --cacert ca/raiz/raiz.crt --cert ca/clientes/admin.crt --key ca/clientes/admin.key \
  https://intranet.rh-vertice.lab/admin

# As chaves entram no contêiner só para leitura (o comando tem que falhar)
docker compose -f servidor/docker-compose.yml exec nginx touch /etc/nginx/certs/teste

testssl.sh https://intranet.rh-vertice.lab
```

No navegador:

1. Instale `ca/raiz/raiz.crt` como autoridade confiável, sem desativar nenhuma verificação.
2. Abra `https://intranet.rh-vertice.lab` e capture a tela do cadeado e dos detalhes do certificado.
3. Importe `ca/clientes/admin.p12` e capture a tela do `/admin`.

## Evidência

Saída de `./scripts/etapas.sh 5`. Os trechos abaixo vêm da saída sem edição; `[...]`
marca linhas omitidas.

```text
$ openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt -brief </dev/null
Protocol version: TLSv1.3
Ciphersuite: TLS_AES_256_GCM_SHA384
Signature type: ecdsa_secp256r1_sha256
Verification: OK
Peer Temp Key: X25519, 253 bits
[...]

$ openssl s_client -connect intranet.rh-vertice.lab:443 -tls1_2 </dev/null
0063FD0A02000000:error:0A00042E:SSL routines:ssl3_read_bytes:tlsv1 alert protocol version:ssl/record/rec_layer_s3.c:910:SSL alert number 70
[...]

$ openssl s_client -connect intranet.rh-vertice.lab:443 -groups secp384r1 </dev/null
0063FD0A02000000:error:0A000410:SSL routines:ssl3_read_bytes:tls alert handshake failure:ssl/record/rec_layer_s3.c:910:SSL alert number 40
[...]

$ openssl s_client -connect intranet.rh-vertice.lab:443 -ciphersuites TLS_CHACHA20_POLY1305_SHA256 </dev/null
0063FD0A02000000:error:0A000410:SSL routines:ssl3_read_bytes:tls alert handshake failure:ssl/record/rec_layer_s3.c:910:SSL alert number 40
[...]

$ curl -sI --cacert ca/raiz/raiz.crt $URL/ | grep -i strict-transport
Strict-Transport-Security: max-age=31536000

$ curl -sI http://intranet.rh-vertice.lab/ | head -1
HTTP/1.1 301 Moved Permanently

$ curl -s http://intranet.rh-vertice.lab/crl/intermediaria.crl | openssl crl -inform DER -noout -issuer -lastupdate -nextupdate
issuer=O=RH Vertice, CN=RH Vertice Intermediaria
lastUpdate=Dec  5 04:14:49 2026 GMT
nextUpdate=Dec 12 04:14:49 2026 GMT

$ curl -s -o /dev/null -w "%{http_code}\n" --cacert ca/raiz/raiz.crt $URL/admin
403

$ curl -s --cacert ca/raiz/raiz.crt --cert ca/clientes/admin.crt --key ca/clientes/admin.key $URL/admin
  <title>Administração · Intranet RH Vértice</title>
    <h1>Área administrativa</h1>
    <p class="suave">Certificado do cliente: <span class="etiqueta">CN=admin,O=RH Vertice</span></p>
[...]

$ docker compose -f servidor/docker-compose.yml exec -T nginx touch /etc/nginx/certs/teste
touch: /etc/nginx/certs/teste: Read-only file system

$ docker run --rm --add-host intranet.rh-vertice.lab:host-gateway drwetter/testssl.sh:3.2 --quiet --color 0 -p -s -f -E $URL | tee /var/folders/63/8hb0jt157g99ylq0jcf2rjtm0000gn/T/tmp.WQNwDAMTAc
 SSLv2      not offered (OK)
 SSLv3      not offered (OK)
 TLS 1      not offered
 TLS 1.1    not offered
 TLS 1.2    not offered
 TLS 1.3    offered (OK): final
 Obsoleted CBC ciphers (AES, ARIA etc.)            not offered
 FS is offered (OK)           TLS_AES_256_GCM_SHA384 TLS_AES_128_GCM_SHA256 
 Elliptic curves offered:     prime256v1 X25519 
 TLS 1.3 sig_algs offered:    ECDSA+SHA256 
 x1302   TLS_AES_256_GCM_SHA384            ECDH 253   AESGCM      256      TLS_AES_256_GCM_SHA384                             
 x1301   TLS_AES_128_GCM_SHA256            ECDH 253   AESGCM      128      TLS_AES_128_GCM_SHA256                             
[...]
```

As capturas do navegador (cadeado e `/admin`) ainda precisam ser feitas.

Verificação automática do `etapas.sh`:

```text
== Verificação da etapa 5 ==
  [ok]     s_client mostra TLS 1.3
  [ok]     -tls1_2 é recusado
  [ok]     curva secp384r1 e suíte ChaCha20, fora da ficha, recusadas
  [ok]     testssl.sh: só TLS 1.3 oferecido
  [ok]     testssl.sh: só as suítes da ficha (AES-128-GCM e AES-256-GCM)
  [ok]     testssl.sh: só as curvas da ficha (X25519 e P-256)
  [ok]     HSTS ativo
  [ok]     CRL publicada por HTTP
  [ok]     /admin recusa quem não tem certificado (403)
  [ok]     /admin aceita o certificado do admin
  [ok]     chaves em volume somente leitura

Etapa 5 concluída: a verificação passou.
```

## Conclusão

A hipótese se confirmou. O `s_client` negociou TLS 1.3 com a suíte `TLS_AES_256_GCM_SHA384`
e o grupo X25519, e validou o certificado (`Verification: OK`). Os três testes fora da ficha
falharam no handshake: TLS 1.2 com o alerta 70 (`protocol version`), e a curva secp384r1 e a
suíte ChaCha20 com o alerta 40 (`handshake failure`).

O `testssl.sh` não encontrou desvios da ficha: só TLS 1.3 oferecido, nenhuma suíte CBC, as duas
suítes AES-GCM, as curvas prime256v1 e X25519 e assinatura ECDSA com SHA-256. O HTTP redireciona
com 301 e publica a CRL, e a resposta HTTPS traz `Strict-Transport-Security: max-age=31536000`.
Sem certificado de cliente, o `/admin` respondeu 403; com o certificado do admin, abriu a página e
mostrou o DN `CN=admin,O=RH Vertice`. O `touch` falhou com `Read-only file system`, então o
contêiner não consegue alterar as chaves.


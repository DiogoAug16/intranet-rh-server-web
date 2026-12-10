# Etapa 5: servidor web

- Data e hora: 05/12/2026, 23:45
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
`./scripts/etapas/05-servidor-web.sh`.

Rode a partir da raiz do repositório.

```bash
# Nomes da ficha e chaves da app
echo "127.0.0.1 intranet.rh-vertice.lab rh.vertice.lab" | sudo tee -a /etc/hosts
printf "CHAVE_SESSAO=%s\nCHAVE_MESTRA=%s\n" $(openssl rand -hex 32) $(openssl rand -hex 32) > app/.env

docker compose up -d --build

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

# O nginx consulta a CRL: o descartável revogado na etapa 4 recebe 400
curl -s -o /dev/null -w "%{http_code}\n" --cacert ca/raiz/raiz.crt --cert ca/clientes/descartavel.crt \
  --key ca/clientes/descartavel.key https://intranet.rh-vertice.lab/admin

# As chaves entram no contêiner só para leitura (o comando tem que falhar)
docker compose exec nginx touch /etc/nginx/certs/teste

testssl.sh https://intranet.rh-vertice.lab
```

No navegador, instalamos `ca/raiz/raiz.crt` como autoridade confiável, sem desativar nenhuma
verificação, abrimos `https://intranet.rh-vertice.lab` e conferimos o cadeado e os detalhes do
certificado. Depois importamos `ca/clientes/admin.p12` e abrimos o `/admin`.

## Evidência

### No terminal

Saída de `./scripts/etapas/05-servidor-web.sh` (`saidas/etapa-05-20261205-234530.txt`). Os trechos abaixo vêm da saída sem edição; `[...]`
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
lastUpdate=Dec  6 03:45:21 2026 GMT
nextUpdate=Dec 13 03:45:21 2026 GMT

$ curl -s -o /dev/null -w "%{http_code}\n" --cacert ca/raiz/raiz.crt $URL/admin
403

$ curl -s --cacert ca/raiz/raiz.crt --cert ca/clientes/admin.crt --key ca/clientes/admin.key $URL/admin
  <title>Administração · Intranet RH Vértice</title>
    <h1>Área administrativa</h1>
    <p class="suave">Certificado do cliente: <span class="etiqueta">CN=admin,O=RH Vertice</span></p>
[...]

$ curl -s -o /dev/null -w "%{http_code}\n" --cacert ca/raiz/raiz.crt --cert ca/clientes/descartavel.crt --key ca/clientes/descartavel.key $URL/admin
400

$ docker compose exec -T nginx touch /etc/nginx/certs/teste
touch: /etc/nginx/certs/teste: Read-only file system

$ testssl.sh --quiet --color 0 -p -s -f -E $URL | tee /var/folders/63/8hb0jt157g99ylq0jcf2rjtm0000gn/T/tmp.2IUMOwxejY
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

Verificação automática do script da etapa:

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
  [ok]     nginx consulta a CRL: o descartável revogado na etapa 4 é recusado (400)
  [ok]     chaves em volume somente leitura

Etapa 5 concluída: a verificação passou.
```

### No navegador

Com a raiz instalada no repositório de confiança do sistema, o navegador abriu
`https://intranet.rh-vertice.lab` sem aviso. Pelo cadeado da barra de endereços, abrimos o
visualizador de certificados.

![Visualizador de certificados do navegador para intranet.rh-vertice.lab: emitido pela RH Vertice Intermediaria, válido de 05/12/2026 a 03/06/2027](img/etapa-05-cadeado.png)

*Figura 1: aba Geral do visualizador de certificados do navegador, com o certificado que o nginx
apresentou no handshake.*

A aba Geral mostra os campos do bloco TBS (*to be signed*) que identificam o certificado, mais
duas impressões digitais que o próprio navegador calcula:

| Campo no navegador | Valor na captura | Campo do X.509 |
|---|---|---|
| Emitido para | CN `intranet.rh-vertice.lab`, O `RH Vertice` | Subject (titular) |
| Emitido por | CN `RH Vertice Intermediaria`, O `RH Vertice` | Issuer (emissor) |
| Período de validade | 05/12/2026 23:45:20 a 03/06/2027 23:45:20 | `notBefore` e `notAfter` |
| Impressões digitais SHA-256 | `dc8cf51b...1409` (certificado) e `393094cb...31c4` (chave pública) | Não fazem parte do certificado |

O emissor é a intermediária, que assinou o certificado na etapa 3. O nginx envia o servidor e a
intermediária no `cadeia.pem`, e o navegador completou o caminho com a raiz que instalamos. Antes de
mostrar a conexão como segura, o navegador fez as verificações descritas em
[O que o cliente confere](../../docs/funcionamento.md#o-que-o-cliente-confere):

- Assinatura: o navegador recalculou o hash do TBS e conferiu a assinatura com a chave pública da
  intermediária; depois fez o mesmo com a intermediária e a raiz. Se alguém trocasse a chave
  pública do servidor, o hash do TBS mudaria e a assinatura da intermediária deixaria de conferir.
- Validade: a data da conexão está entre `notBefore` e `notAfter`.
- Nome: `intranet.rh-vertice.lab` aparece no Subject Alternative Name, junto com `rh.vertice.lab`
  e `localhost`.
- Uso: o Extended Key Usage traz `TLS Web Server Authentication` (`serverAuth`).

O navegador mostra as datas no fuso da máquina (UTC−4), e o OpenSSL mostra em GMT: 23:45:20 de 05/12 na
captura é o mesmo instante que 03:45:20 GMT de 06/12 no certificado. De 05/12/2026 a 03/06/2027 são os 180 dias que a
ficha define para o servidor.

As impressões digitais são o SHA-256 do certificado inteiro (em DER) e o SHA-256 da chave pública.
Basta mudar um bit da entrada para o hash dar outro resultado, então duas impressões iguais indicam
o mesmo certificado. Recalculamos as duas no terminal a partir do `cadeia.pem`, cujo
primeiro certificado é o do servidor, e elas batem com a Figura 1. Ou seja, o navegador recebeu o
certificado que a etapa 3 emitiu:

```text
$ openssl x509 -in servidor/certs/cadeia.pem -noout -fingerprint -sha256
sha256 Fingerprint=DC:8C:F5:1B:14:1B:9B:72:1D:E9:F2:CD:9D:EF:4F:C0:A1:F5:9C:28:BC:FF:72:E8:6B:51:1C:C4:53:F6:14:09

$ openssl x509 -in servidor/certs/cadeia.pem -noout -pubkey | openssl pkey -pubin -outform DER | openssl dgst -sha256
SHA2-256(stdin)= 393094cb431ee6277984eb421ab6e9f45f5309d03f8edbc69a565d7daf7631c4
```

Depois importamos o `admin.p12` e abrimos `/admin`. O nginx pede certificado de cliente em todo
handshake (`ssl_verify_client optional`), então o navegador mostrou a janela de escolha do certificado.

![Área administrativa aberta no navegador com o certificado do admin, mostrando CN=admin,O=RH Vertice e os usuários cadastrados](img/etapa-05-admin.png)

*Figura 2: área administrativa aberta no navegador com o certificado do admin.*

No TLS 1.3, o cliente responde ao pedido do servidor com duas mensagens. A *Certificate* leva o
certificado do admin. A *CertificateVerify* leva uma assinatura ECDSA P-256, feita com a chave
privada do admin, sobre o histórico do handshake. Só quem tem a chave privada consegue produzir
essa assinatura, por isso o `.p12` guarda a chave junto com o certificado e pede senha para abrir.
O nginx validou a cadeia com o `cas.pem`, procurou o número de série na CRL e, com tudo certo,
passou o DN do titular para a app no cabeçalho `X-Cliente-DN`.

A página mostra esse DN como `CN=admin,O=RH Vertice`, o mesmo do `curl` com o certificado do admin.
A ordem é a inversa da que o `openssl x509` mostra (`O=RH Vertice, CN=admin`) porque o nginx
escreve o DN começando pelo CN. A lista mostra só os nomes de usuário,
sem os hashes das senhas:

- `teste`: criamos no navegador.
- `teste1` e `teste2`: os comandos da etapa 6 cadastram.
- `verifica_a_235030` e `verifica_b_235030`: a verificação da etapa 6 cadastra, com a hora da
  execução (23:50:30) no nome.

O `/admin` respondeu de três formas, conforme o certificado:

| Certificado de cliente | Quem decide | Resposta |
|---|---|---|
| Nenhum | nginx (`$ssl_client_verify` diferente de `SUCCESS`) | 403 |
| `admin`, válido | nginx valida e a app mostra a página | 200, Figura 2 |
| `descartavel`, revogado na etapa 4 | nginx encontra o número de série na CRL | 400 |

## Conclusão

A hipótese se confirmou. O `s_client` negociou TLS 1.3 com a suíte `TLS_AES_256_GCM_SHA384`
e o grupo X25519, e validou o certificado (`Verification: OK`). Os três testes fora da ficha
falharam no handshake: TLS 1.2 com o alerta 70 (`protocol version`), e a curva secp384r1 e a
suíte ChaCha20 com o alerta 40 (`handshake failure`).

O `testssl.sh` não encontrou desvios da ficha: só TLS 1.3 oferecido, nenhuma suíte CBC, as duas
suítes AES-GCM, as curvas prime256v1 e X25519 e assinatura ECDSA com SHA-256. O HTTP redireciona
com 301 e publica a CRL, e a resposta HTTPS traz `Strict-Transport-Security: max-age=31536000`.
O `max-age` está em segundos e equivale a um ano, o tempo em que o navegador vai usar só HTTPS
para o site depois da primeira visita:

$$
31\,536\,000 \text{ s} = 365 \times 24 \times 3600 \text{ s} = 1 \text{ ano}
$$

Sem certificado de cliente, o `/admin` respondeu 403; com o certificado do admin, abriu a página e
mostrou o DN `CN=admin,O=RH Vertice`. Com o descartável revogado na etapa 4, respondeu 400: o nginx
consultou a CRL e recusou o certificado antes de a requisição chegar à app. O `touch` falhou com
`Read-only file system`, então o contêiner não consegue alterar as chaves.

No navegador, com a raiz instalada no sistema e sem nenhuma verificação desativada, o site abriu com a
conexão segura (Figura 1). O certificado foi emitido pela intermediária e vale 180 dias, como pede
a ficha, e as impressões digitais da captura batem com as do `cadeia.pem`. Com o `admin.p12`
importado, o navegador apresentou o certificado do admin, e a área administrativa abriu com o DN dele
(Figura 2).

A Figura 3 mostra onde o Diffie-Hellman entra no handshake do TLS 1.3. No `client hello`, o
cliente já manda o grupo e a sua parte pública da troca de chaves, apostando no grupo que o
servidor vai aceitar. No `server hello`, o servidor escolhe a suíte, devolve a parte pública dele e
envia o certificado assinado. Cada lado combina a parte pública recebida com o próprio número
secreto, sorteado para esta conexão, e os dois chegam ao mesmo segredo sem que ele passe pela
rede. É o ECDHE no grupo X25519 que o `s_client` negociou: as partes públicas viajam na extensão
`key_share`, e do segredo comum o TLS deriva as chaves do AES-GCM. Tudo cabe em uma ida e volta,
por isso o slide fala em "1 RTT".

![Handshake do TLS 1.3: o cliente envia o client hello com as suítes e os parâmetros do Diffie-Hellman, o servidor responde com o server hello, a suíte escolhida e a parte dele do Diffie-Hellman, e o cliente confere o certificado e gera a chave](img/etapa-05-tls13-handshake.png)

*Figura 3: handshake do TLS 1.3 em uma ida e volta ("1 RTT"). "supported cipher suites" e
"selected cipher suite" são as suítes oferecidas e a escolhida, e "DH key agreement protocol,
parameters" é o grupo com a parte pública do Diffie-Hellman. À direita: (1) o cliente supõe o
protocolo de acordo de chaves e lista as suítes que aceita; (2) o servidor escolhe o protocolo e a
suíte e envia o certificado assinado; (3) o cliente confere o certificado, gera a chave e já pode
fazer o pedido HTTPS. Fonte: J. F. Kurose e K. W. Ross, slides do capítulo 8 de "Computer
Networking: A Top-Down Approach", 9.ª ed., Pearson, 2025, slide 8-72
([PDF](https://www.sfu.ca/~ljilja/ENSC427/News/Kurose_Ross/Chapter_8_v9.0.pdf)). © J. F. Kurose e
K. W. Ross; os autores liberam o uso dos slides com citação da fonte.*

A Figura 4 junta o caminho de um pedido. Pela porta 80, o nginx só redireciona para HTTPS e
publica a CRL em `/crl/`. Pela porta 443, ele negocia o TLS da ficha e repassa o pedido à app na
porta 5000. No `/admin`, ele confere antes o certificado de cliente, e a app só recebe o pedido
do admin válido.

![O navegador fala com o nginx na porta 80, que redireciona para HTTPS e publica a CRL, e na porta 443, com TLS 1.3 e AES-GCM, que repassa à app na porta 5000; no /admin, sem certificado dá 403, com o descartavel revogado dá 400 e com o admin dá 200](img/etapa-05-caminho.png)

*Figura 4: o caminho de um pedido do navegador até a app, com as três respostas do `/admin`.*

# Etapa 3: certificados do servidor e do cliente

- Data e hora: 05/12/2026, 23:45
- Autor(es): Diogo Augusto e Lucas Ribeiro

## Objetivo

Dar identidade ao servidor, para o cliente saber que fala com o site certo, e ao
administrador, para o servidor saber quem é o cliente (mTLS).

## Parâmetros da ficha

- Algoritmo do servidor e do cliente: ECDSA P-256.
- Validade: servidor 180 dias, cliente 60 dias.
- SANs: intranet.rh-vertice.lab; rh.vertice.lab; localhost.

## O que a verificação precisa mostrar

- `openssl verify` aceitando a cadeia.
- SANs iguais aos da ficha.

## Hipótese

Esperamos que o certificado do servidor traga os três SANs da ficha
(`intranet.rh-vertice.lab`, `rh.vertice.lab` e `localhost`), uso `serverAuth`, chave EC na curva
prime256v1 e validade de 180 dias, com assinatura `sha256WithRSAEncryption`, já que a
intermediária é RSA. O certificado do admin deve ter `clientAuth` e validade de 60 dias. O
`openssl verify` deve aceitar os dois, e o `cadeia.pem` deve ter dois certificados: o do
servidor, emitido pela intermediária, e o da intermediária, emitido pela raiz.

## Comandos

Para rodar a etapa, conferir a verificação e gravar a saída em `caderno/etapas/saidas/`:
`./scripts/etapas/03-certificados.sh`.

Rode a partir da raiz do repositório. O OpenSSL pede a senha da intermediária e a senha do `.p12`.

```bash
./ca/emitir_servidor.sh
./ca/emitir_cliente.sh admin

# Servidor: SANs, usos, CRL Distribution Points e validade
openssl x509 -in ca/intermediaria/servidor.crt -noout -subject -issuer -dates \
  -ext subjectAltName,keyUsage,extendedKeyUsage,crlDistributionPoints
openssl x509 -in ca/intermediaria/servidor.crt -noout -text | grep -E "Public-Key|ASN1 OID|Signature Algorithm"

# Cliente: uso clientAuth, validade e o PKCS#12 com senha
openssl x509 -in ca/clientes/admin.crt -noout -subject -dates -ext extendedKeyUsage
openssl pkcs12 -in ca/clientes/admin.p12 -noout -info

# Cadeia
openssl verify -CAfile ca/raiz/raiz.crt -untrusted ca/intermediaria/intermediaria.crt \
  ca/intermediaria/servidor.crt ca/clientes/admin.crt
openssl crl2pkcs7 -nocrl -certfile servidor/certs/cadeia.pem | openssl pkcs7 -print_certs -noout
```

## Evidência

Saída de `./scripts/etapas/03-certificados.sh` (`saidas/etapa-03-20261205-234520.txt`). Os trechos abaixo vêm da saída sem edição; `[...]`
marca linhas omitidas.

```text
$ ./ca/emitir_servidor.sh
Certificate is to be certified until Jun  4 03:45:20 2027 GMT (180 days)
[...]

$ ./ca/emitir_cliente.sh admin
Certificate is to be certified until Feb  4 03:45:20 2027 GMT (60 days)
[...]

$ openssl x509 -in ca/intermediaria/servidor.crt -noout -subject -issuer -dates -ext subjectAltName,keyUsage,extendedKeyUsage,crlDistributionPoints
subject=O=RH Vertice, CN=intranet.rh-vertice.lab
issuer=O=RH Vertice, CN=RH Vertice Intermediaria
notBefore=Dec  6 03:45:20 2026 GMT
notAfter=Jun  4 03:45:20 2027 GMT
X509v3 Key Usage: critical
    Digital Signature
X509v3 Extended Key Usage: 
    TLS Web Server Authentication
X509v3 CRL Distribution Points: 
    Full Name:
      URI:http://intranet.rh-vertice.lab/crl/intermediaria.crl

X509v3 Subject Alternative Name: 
    DNS:intranet.rh-vertice.lab, DNS:rh.vertice.lab, DNS:localhost

$ openssl x509 -in ca/intermediaria/servidor.crt -noout -text | grep -E "Public-Key|ASN1 OID|Signature Algorithm"
        Signature Algorithm: sha256WithRSAEncryption
                Public-Key: (256 bit field, 128 bit security level)
                ASN1 OID: prime256v1
    Signature Algorithm: sha256WithRSAEncryption

$ openssl x509 -in ca/clientes/admin.crt -noout -subject -dates -ext extendedKeyUsage
subject=O=RH Vertice, CN=admin
notBefore=Dec  6 03:45:20 2026 GMT
notAfter=Feb  4 03:45:20 2027 GMT
X509v3 Extended Key Usage: 
    TLS Web Client Authentication

$ openssl pkcs12 -in ca/clientes/admin.p12 -noout -info -passin env:SENHA_P12
MAC: sha256, Iteration 2048
MAC length: 32, salt length: 16
PKCS7 Encrypted data: PBES2, PBKDF2, AES-256-CBC, Iteration 2048, PRF hmacWithSHA256
Certificate bag
Certificate bag
PKCS7 Data
Shrouded Keybag: PBES2, PBKDF2, AES-256-CBC, Iteration 2048, PRF hmacWithSHA256

$ openssl verify -CAfile ca/raiz/raiz.crt -untrusted ca/intermediaria/intermediaria.crt ca/intermediaria/servidor.crt ca/clientes/admin.crt
ca/intermediaria/servidor.crt: OK
ca/clientes/admin.crt: OK

$ openssl crl2pkcs7 -nocrl -certfile servidor/certs/cadeia.pem | openssl pkcs7 -print_certs -noout
subject=O=RH Vertice, CN=intranet.rh-vertice.lab
issuer=O=RH Vertice, CN=RH Vertice Intermediaria

subject=O=RH Vertice, CN=RH Vertice Intermediaria
issuer=O=RH Vertice, CN=RH Vertice Raiz
```

Verificação automática do script da etapa:

```text
== Verificação da etapa 3 ==
  [ok]     SANs do servidor iguais aos da ficha
  [ok]     servidor e admin em ECDSA P-256
  [ok]     servidor com serverAuth e admin com clientAuth
  [ok]     servidor com 180 dias e admin com 60 dias
  [ok]     openssl verify aceita a cadeia do servidor e do admin
  [ok]     cadeia.pem com servidor + intermediária
  [ok]     admin.p12 protegido por senha

Etapa 3 concluída: a verificação passou.
```

## Conclusão

A hipótese se confirmou. O certificado do servidor tem exatamente os três SANs da ficha
(`intranet.rh-vertice.lab`, `rh.vertice.lab` e `localhost`), uso `TLS Web Server Authentication`,
chave EC na curva prime256v1 (P-256) e assinatura `sha256WithRSAEncryption`, feita pela
intermediária RSA. Ele vale 180 dias, até 04/06/2027, e traz a URL da CRL. O certificado do admin
tem `TLS Web Client Authentication` e vale 60 dias, até 04/02/2027.

As validades caem da raiz para a folha (12 anos, 6 anos, 180 dias, 60 dias). Um certificado de
cliente vazado vale por pouco tempo, mesmo que ninguém o revogue.

O certificado é ECDSA P-256 e a assinatura é RSA porque cada campo fala de uma chave diferente: o
campo da chave pública traz a chave do titular, e o algoritmo de assinatura diz qual chave assinou,
a da intermediária.

O `admin.p12` protege a chave com PBES2, PBKDF2 e AES-256-CBC, e a integridade com MAC SHA-256; a
verificação conferiu que ele não abre sem senha. O `openssl verify` aceitou os dois certificados, e
o `cadeia.pem` tem os dois esperados: o do servidor, emitido pela intermediária, e o da
intermediária, emitido pela raiz.

Neste laboratório, a máquina do usuário e a CA são o mesmo computador. O `emitir_cliente.sh`
separa os dois lados: a chave nasce em `ca/clientes/` e só a CSR é assinada pela CA.

A Figura 1 mostra os dois certificados lado a lado. Os dois têm chave ECDSA P-256 e assinatura RSA
da intermediária; o que muda é o uso, a validade e o caminho de cada um. O do servidor vai no
`cadeia.pem` para o nginx, e o do admin vai no `admin.p12` para o navegador.

![A RH Vertice Intermediaria emite dois certificados: o do servidor intranet.rh-vertice.lab, com os três SANs, serverAuth e 180 dias, e o do admin, com clientAuth, 60 dias e entregue no admin.p12](img/etapa-03-certificados.png)

*Figura 1: os certificados do servidor e do admin emitidos nesta etapa.*

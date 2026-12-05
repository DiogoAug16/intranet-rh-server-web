# Falha 2: intermediária sem pathLen e sem keyUsage

- Data e hora:
- Autor(es): Diogo Augusto e Lucas Ribeiro

## Evidência esperada pelo enunciado

Clientes diferentes validam de formas diferentes.

## Hipótese

Esperamos que o `openssl verify` comum aceite a cadeia, porque sem `-x509_strict` o OpenSSL
trata a falta de keyUsage numa CA como permissão para qualquer uso. Com `-x509_strict`, ele deve
recusar a intermediária por falta de keyUsage. O curl deve aceitar, como o `verify` comum, e os
navegadores, que aplicam regras mais rígidas, podem recusar. Sem pathLen, a intermediária fraca
também poderia assinar outra CA abaixo dela.

## Injeção

Rode de dentro de `ca/`, numa branch da falha. O OpenSSL pede a senha da raiz.

```bash
git switch -c falha-2
cd ca

# Intermediária "fraca": só CA:TRUE, sem pathlen e sem keyUsage
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:4096 -out intermediaria/fraca.key
openssl req -config openssl.cnf -new -key intermediaria/fraca.key -subj "/CN=Intermediaria Fraca" -out intermediaria/fraca.csr
openssl ca -config openssl.cnf -name ca_raiz -batch -notext -days 365 -extfile <(echo "basicConstraints=CA:TRUE") \
  -in intermediaria/fraca.csr -out intermediaria/fraca.crt
openssl x509 -in intermediaria/fraca.crt -noout -ext basicConstraints,keyUsage

# Certificado do servidor emitido pela intermediária fraca
openssl x509 -req -in intermediaria/servidor.csr -CA intermediaria/fraca.crt -CAkey intermediaria/fraca.key -days 180 \
  -copy_extensions copy -extfile <(echo "extendedKeyUsage=serverAuth") -out intermediaria/servidor_fraca.crt

# Validação normal e estrita
openssl verify -CAfile raiz/raiz.crt -untrusted intermediaria/fraca.crt intermediaria/servidor_fraca.crt
openssl verify -x509_strict -CAfile raiz/raiz.crt -untrusted intermediaria/fraca.crt intermediaria/servidor_fraca.crt

# Coloca a cadeia fraca no servidor
cat intermediaria/servidor_fraca.crt intermediaria/fraca.crt > ../servidor/certs/cadeia.pem
docker compose exec nginx nginx -s reload
curl --cacert raiz/raiz.crt https://intranet.rh-vertice.lab
```

No Edge e no Safari, abrimos `https://intranet.rh-vertice.lab` numa janela anônima.

## Evidência

<!-- Capturas: salve cada imagem em caderno/falhas/img/ com o nome abaixo e troque este
comentário pelas linhas de imagem:
![descrição da captura](img/falha-02-edge.png)
![descrição da captura](img/falha-02-safari.png)
-->

<!-- Cole a saída dos comandos e as capturas dos navegadores. -->

| Cliente | Aceita a cadeia fraca? | Mensagem |
|---|---|---|
| `openssl verify` | | |
| `openssl verify -x509_strict` | | |
| curl | | |
| Edge | | |
| Safari | | |

## Correção

O certificado correto da etapa 3 continua em `ca/intermediaria/servidor.crt`. A correção volta a
cadeia para ele e para a intermediária com restrições, ainda de dentro de `ca/`:

```bash
cat intermediaria/servidor.crt intermediaria/intermediaria.crt > ../servidor/certs/cadeia.pem
docker compose exec nginx nginx -s reload
cd ..
```

## Reteste

```bash
openssl verify -x509_strict -CAfile ca/raiz/raiz.crt -untrusted ca/intermediaria/intermediaria.crt \
  ca/intermediaria/servidor.crt
curl -s -o /dev/null -w "%{http_code}\n" --cacert ca/raiz/raiz.crt https://intranet.rh-vertice.lab
```

<!-- Cole a saída do reteste. -->

## Conclusão

<!-- A hipótese se confirmou? Por quê? -->

# Falha 2: intermediária sem pathLen e sem keyUsage

- Data e hora: 05/12/2026, 23:50
- Autor(es): Diogo Augusto e Lucas Ribeiro

## Evidência esperada pelo enunciado

Clientes diferentes validam de formas diferentes.

## Hipótese

Esperamos que o `openssl verify` comum aceite a cadeia, porque sem `-x509_strict` o OpenSSL
trata a falta de keyUsage numa CA como permissão para qualquer uso. Com `-x509_strict`, ele deve
recusar a intermediária por falta de keyUsage. O curl deve aceitar, como o `verify` comum, e o
navegador, que aplica regras mais rígidas, pode recusar. Sem pathLen, a intermediária fraca
também poderia assinar outra CA abaixo dela.

## Injeção

Para rodar a falha inteira (injeção, evidência, correção e reteste) e gravar a saída em
`caderno/falhas/saidas/`: `./scripts/falhas/02-intermediaria-sem-restricoes.sh`. Os comandos abaixo são os mesmos, um a um.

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

# A mesma conexão com validação comum e estrita: s_client e Python
openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile raiz/raiz.crt -verify_return_error -brief </dev/null
openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile raiz/raiz.crt -x509_strict -verify_return_error -brief </dev/null
python3 ../falhas/falha2_cliente.py
```

No navegador, abrimos `https://intranet.rh-vertice.lab` numa janela anônima.

## Evidência

### No terminal

Saída de `./scripts/falhas/02-intermediaria-sem-restricoes.sh` (`saidas/falha-02-20261205-235046.txt`). Os trechos abaixo vêm da saída
sem edição; `[...]` marca linhas omitidas.

```text
Certificate is to be certified until Dec  6 03:50:46 2027 GMT (365 days)
[...]
X509v3 Basic Constraints: 
    CA:TRUE

$ openssl verify -CAfile raiz/raiz.crt -untrusted intermediaria/fraca.crt intermediaria/servidor_fraca.crt
intermediaria/servidor_fraca.crt: OK

$ openssl verify -x509_strict -CAfile raiz/raiz.crt -untrusted intermediaria/fraca.crt intermediaria/servidor_fraca.crt
O=RH Vertice, CN=intranet.rh-vertice.lab
error 85 at 0 depth lookup: Missing Authority Key Identifier
CN=Intermediaria Fraca
error 92 at 1 depth lookup: CA cert does not include key usage extension
CN=Intermediaria Fraca
error 85 at 1 depth lookup: Missing Authority Key Identifier
CN=Intermediaria Fraca
error 86 at 1 depth lookup: Missing Subject Key Identifier
error intermediaria/servidor_fraca.crt: verification failed

$ openssl x509 -in ../servidor/certs/cadeia.pem -noout -issuer
issuer=CN=Intermediaria Fraca

$ curl -s --cacert raiz/raiz.crt https://intranet.rh-vertice.lab | grep "<title>"
  <title>Intranet RH Vértice</title>
```

O `x509 -ext basicConstraints,keyUsage` mostrou só `CA:TRUE`: a intermediária fraca não tem
`pathlen` nem `keyUsage`.

### No navegador

O navegador abriu a página normalmente, sem nenhum aviso. Ele só pediu um certificado de
cliente, como em todo acesso, porque o nginx faz esse pedido no handshake por causa do mTLS do
`/admin`.

### Resultado de cada cliente

| Cliente | Aceita a cadeia fraca? | Mensagem |
|---|---|---|
| `openssl verify` | Sim | `intermediaria/servidor_fraca.crt: OK` |
| `openssl verify -x509_strict` | Não | `error 92: CA cert does not include key usage extension`, mais os erros 85 e 86 |
| curl | Sim | Baixou a página inicial |
| Navegador | Sim | Abriu a página sem aviso |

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
openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt -x509_strict \
  -verify_return_error -brief </dev/null
```

Saída da mesma execução, sem edição; `[...]` marca linhas omitidas:

```text
$ openssl x509 -in servidor/certs/cadeia.pem -noout -issuer
issuer=O=RH Vertice, CN=RH Vertice Intermediaria

$ openssl verify -x509_strict -CAfile ca/raiz/raiz.crt -untrusted ca/intermediaria/intermediaria.crt ca/intermediaria/servidor.crt
ca/intermediaria/servidor.crt: OK

$ curl -s -o /dev/null -w "%{http_code}\n" --cacert ca/raiz/raiz.crt https://intranet.rh-vertice.lab
200

$ openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt -x509_strict -verify_return_error -brief </dev/null 2>&1 | grep -E "CONNECTION|Peer certificate|Verification"
CONNECTION ESTABLISHED
Peer certificate: O=RH Vertice, CN=intranet.rh-vertice.lab
Verification: OK
```

## Conclusão

A hipótese se confirmou em parte. O `openssl verify` comum e o curl aceitaram a cadeia fraca, e o
`openssl verify -x509_strict` recusou, como previmos. O navegador, que esperávamos mais rígido,
também aceitou.

O navegador e o curl seguem o algoritmo de validação do X.509, que só confere o `keyCertSign`
quando a extensão `keyUsage` existe. Sem a extensão, a chave vale para qualquer uso, e basta o
`CA:TRUE`. A validação estrita cobra também o que a CA deveria ter colocado no certificado: o
`keyUsage` com `keyCertSign` (erro 92) e os identificadores de chave AKI e SKI (erros 85 e 86).

A mesma cadeia passou num cliente e foi barrada em outro, então a proteção não pode depender de
quem valida. Sem `pathlen`, a intermediária fraca pode assinar outra CA abaixo dela, e os clientes
que aceitaram esta cadeia aceitariam também um certificado dessa sub-CA para qualquer site. Na
intermediária correta, `pathlen:0` e o `keyUsage` limitam o que ela assina, seja qual for o
cliente.

No reteste, com a cadeia de volta à intermediária da etapa 3, a validação estrita passou: o
`verify -x509_strict` deu `OK`, e o `s_client` com `-x509_strict` conectou ao servidor com
`Verification: OK`. A intermediária correta tem tudo o que o modo estrito cobra, então ela passa
nos clientes comuns e nos estritos.

# Falha 1: certificado vencido ou SAN errado

- Data e hora: 05/12/2026, 23:50
- Autor(es): Diogo Augusto e Lucas Ribeiro

## Evidência esperada pelo enunciado

Erro em curl, navegador e `s_client`, com mensagens diferentes.

## Hipótese

Esperamos que os três clientes recusem os dois certificados, cada um com a sua mensagem.
Para o certificado vencido, o curl deve dizer `certificate has expired`, o `s_client` deve dar o
mesmo erro e o navegador deve mostrar `NET::ERR_CERT_DATE_INVALID`. Para o SAN errado, o curl deve
dizer que nenhum nome alternativo confere com o host, o `s_client` deve acusar
`hostname mismatch` e o navegador deve mostrar `NET::ERR_CERT_COMMON_NAME_INVALID`.

## Injeção

Para rodar a falha inteira (injeção, evidência, correção e reteste) e gravar a saída em
`caderno/falhas/saidas/`: `./scripts/falhas/01-certificado-vencido-ou-san-errado.sh`. Os comandos abaixo são os mesmos, um a um.

Rode de dentro de `ca/`, numa branch da falha. O OpenSSL pede a senha da intermediária.

```bash
git switch -c falha-1
cd ca

# 1a. Certificado vencido: mesma chave do servidor, datas no passado
openssl req -config openssl.cnf -new -key ../servidor/certs/servidor.key -subj "/CN=intranet.rh-vertice.lab" \
  -addext "subjectAltName=DNS:intranet.rh-vertice.lab,DNS:rh.vertice.lab,DNS:localhost" -out intermediaria/vencido.csr
openssl ca -config openssl.cnf -name ca_intermediaria -batch -notext -extensions ext_servidor \
  -startdate 20250101000000Z -enddate 20250201000000Z -in intermediaria/vencido.csr -out intermediaria/vencido.crt
cat intermediaria/vencido.crt intermediaria/intermediaria.crt > ../servidor/certs/cadeia.pem
docker compose exec nginx nginx -s reload

# Testes do certificado vencido
curl --cacert raiz/raiz.crt https://intranet.rh-vertice.lab
openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile raiz/raiz.crt \
  -verify_hostname intranet.rh-vertice.lab -verify_return_error </dev/null

# 1b. SAN errado: certificado válido, mas para outro nome
openssl req -config openssl.cnf -new -key ../servidor/certs/servidor.key -subj "/CN=intranet.rh-vertice.lab" \
  -addext "subjectAltName=DNS:outro.rh-vertice.lab" -out intermediaria/san_errado.csr
openssl ca -config openssl.cnf -name ca_intermediaria -batch -notext -days 180 -extensions ext_servidor \
  -in intermediaria/san_errado.csr -out intermediaria/san_errado.crt
cat intermediaria/san_errado.crt intermediaria/intermediaria.crt > ../servidor/certs/cadeia.pem
docker compose exec nginx nginx -s reload

# Testes do SAN errado
curl --cacert raiz/raiz.crt https://intranet.rh-vertice.lab
openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile raiz/raiz.crt \
  -verify_hostname intranet.rh-vertice.lab -verify_return_error </dev/null
```

No navegador, abrimos `https://intranet.rh-vertice.lab` depois de cada injeção.

## Evidência

### No terminal

Saída de `./scripts/falhas/01-certificado-vencido-ou-san-errado.sh` (`saidas/falha-01-20261205-235039.txt`). Os trechos abaixo vêm da saída
sem edição; `[...]` marca linhas omitidas.

Certificado vencido:

```text
Certificate is to be certified until Feb  1 00:00:00 2025 GMT (-673 days)
[...]
curl: (60) SSL certificate problem: certificate has expired
[...]
depth=2 O=RH Vertice, CN=RH Vertice Raiz
verify return:1
depth=1 O=RH Vertice, CN=RH Vertice Intermediaria
verify return:1
depth=0 CN=intranet.rh-vertice.lab
verify error:num=10:certificate has expired
notAfter=Feb  1 00:00:00 2025 GMT
[...]
   v:NotBefore: Jan  1 00:00:00 2025 GMT; NotAfter: Feb  1 00:00:00 2025 GMT
[...]
Verify return code: 10 (certificate has expired)
```

SAN errado:

```text
Certificate is to be certified until Jun  4 03:50:41 2027 GMT (180 days)
[...]
curl: (60) SSL: no alternative certificate subject name matches target host name 'intranet.rh-vertice.lab'
[...]
depth=0 CN=intranet.rh-vertice.lab
verify error:num=62:hostname mismatch
[...]
   v:NotBefore: Dec  6 03:50:41 2026 GMT; NotAfter: Jun  4 03:50:41 2027 GMT
[...]
Verify return code: 62 (hostname mismatch)
```

### No navegador

Com cada certificado no ar, abrimos `https://intranet.rh-vertice.lab` no navegador, que já confia na
nossa raiz desde a etapa 5.

![Navegador com "Sua conexão não é privada" e o código NET::ERR_CERT_DATE_INVALID para intranet.rh-vertice.lab](img/falha-01-navegador-vencido.png)

*Figura 1: navegador com o certificado vencido no servidor.*

![Navegador com "Sua conexão não é privada" e o código NET::ERR_CERT_COMMON_NAME_INVALID para intranet.rh-vertice.lab](img/falha-01-navegador-san-errado.png)

*Figura 2: navegador com o certificado emitido para `outro.rh-vertice.lab`.*

As duas páginas têm o mesmo título, "Sua conexão não é privada", e o mesmo aviso. O que muda é o
código abaixo do aviso: `NET::ERR_CERT_DATE_INVALID` para o vencido e
`NET::ERR_CERT_COMMON_NAME_INVALID` para o SAN errado. Para quem usa o site, o navegador esconde a
causa atrás de uma mensagem genérica; o código fica para quem precisa diagnosticar.

### Mensagem de cada cliente

| Cliente | Certificado vencido | SAN errado |
|---|---|---|
| curl | `(60) SSL certificate problem: certificate has expired` | `(60) SSL: no alternative certificate subject name matches target host name` |
| `s_client` | `verify error:num=10:certificate has expired` | `verify error:num=62:hostname mismatch` |
| Navegador | `NET::ERR_CERT_DATE_INVALID` (Figura 1) | `NET::ERR_CERT_COMMON_NAME_INVALID` (Figura 2) |

## Correção

O certificado correto da etapa 3 continua em `ca/intermediaria/servidor.crt`, com a mesma chave do
servidor. A correção volta a cadeia para ele, ainda de dentro de `ca/`:

```bash
cat intermediaria/servidor.crt intermediaria/intermediaria.crt > ../servidor/certs/cadeia.pem
docker compose exec nginx nginx -s reload
cd ..
```

## Reteste

```bash
curl -s -o /dev/null -w "%{http_code}\n" --cacert ca/raiz/raiz.crt https://intranet.rh-vertice.lab
openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt \
  -verify_hostname intranet.rh-vertice.lab -verify_return_error -brief </dev/null
```

Saída da mesma execução, sem edição; `[...]` marca linhas omitidas:

```text
$ curl -s -o /dev/null -w "%{http_code}\n" --cacert ca/raiz/raiz.crt https://intranet.rh-vertice.lab
200

$ openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt -verify_hostname intranet.rh-vertice.lab -verify_return_error -brief </dev/null
CONNECTION ESTABLISHED
Protocol version: TLSv1.3
Ciphersuite: TLS_AES_256_GCM_SHA384
[...]
Peer certificate: O=RH Vertice, CN=intranet.rh-vertice.lab
[...]
Verification: OK
Verified peername: intranet.rh-vertice.lab
[...]
```

## Conclusão

A hipótese se confirmou. Os três clientes recusaram os dois certificados, cada um com a sua
mensagem, e o navegador mostrou os códigos que previmos.

Nos dois casos, a assinatura estava correta: os dois certificados foram emitidos pela nossa
intermediária, e o `s_client` subiu a cadeia até a raiz sem erro (`depth=2` e `depth=1` com
`verify return:1`). A recusa veio de outros dois critérios que o cliente confere em todo
certificado ([`funcionamento.md`](../../docs/funcionamento.md#o-que-o-cliente-confere)). O cliente
só aceita o certificado se as duas condições valem: a data da conexão está entre o `notBefore` e o
`notAfter`, e o nome acessado está no SAN.

- No vencido, o `notAfter` era 01/02/2025, antes da data da conexão, e a primeira condição falhou.
  O `openssl ca` até avisou na emissão: `(-673 days)`, ou seja, o certificado já nasceu vencido
  havia 673 dias.
- No SAN errado, a validade estava em dia (180 dias, até 04/06/2027), mas o único nome do
  certificado era `outro.rh-vertice.lab`, e a segunda condição falhou. Um certificado legítimo, emitido pela CA
  certa para outro nome, não serve para se passar por `intranet.rh-vertice.lab`.

A Figura 1 resume as duas perguntas. O navegador pede a intranet, recebe o certificado e confere
a data e o nome. Cada injeção derruba uma das perguntas, e cada uma tem o seu código de erro.

![Navegador pede https://intranet.rh-vertice.lab e recebe o certificado; depois confere a validade, que falha no certificado vencido com NET::ERR_CERT_DATE_INVALID, e o nome no SAN, que falha no SAN errado com NET::ERR_CERT_COMMON_NAME_INVALID](img/falha-01-verificacoes.png)

*Figura 1: as duas conferências que derrubaram os certificados da injeção, com as datas e o SAN
usados nesta falha.*

O `CN=intranet.rh-vertice.lab` do certificado com SAN errado não salvou a conexão: quando o
certificado tem a extensão Subject Alternative Name, os clientes conferem só os nomes dela e
ignoram o CN.

A correção voltou a cadeia para o certificado da etapa 3, e o reteste deu `200` no curl e
`Verification: OK` no `s_client`, com `Verified peername: intranet.rh-vertice.lab`.

# Falha 1: certificado vencido ou SAN errado

- Data e hora:
- Autor(es): Diogo Augusto e Lucas Ribeiro

## Evidência esperada pelo enunciado

Erro em curl, navegador e `s_client`, com mensagens diferentes.

## Hipótese

Esperamos que os três clientes recusem os dois certificados, cada um com a sua mensagem.
Para o certificado vencido, o curl deve dizer `certificate has expired`, o `s_client` deve dar o
mesmo erro e o Chrome deve mostrar `NET::ERR_CERT_DATE_INVALID`. Para o SAN errado, o curl deve
dizer que nenhum nome alternativo confere com o host, o `s_client` deve acusar
`hostname mismatch` e o Chrome deve mostrar `NET::ERR_CERT_COMMON_NAME_INVALID`.

## Injeção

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
docker compose -f ../servidor/docker-compose.yml exec nginx nginx -s reload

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
docker compose -f ../servidor/docker-compose.yml exec nginx nginx -s reload

# Testes do SAN errado
curl --cacert raiz/raiz.crt https://intranet.rh-vertice.lab
openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile raiz/raiz.crt \
  -verify_hostname intranet.rh-vertice.lab -verify_return_error </dev/null
```

No navegador, abra `https://intranet.rh-vertice.lab` depois de cada injeção e capture a tela do erro.

## Evidência

<!-- Capturas: salve cada imagem em caderno/falhas/img/ com o nome abaixo e troque este
comentário pelas linhas de imagem:
![descrição da captura](img/falha-01-navegador-vencido.png)
![descrição da captura](img/falha-01-navegador-san-errado.png)
-->

<!-- Cole a saída de cada teste e as capturas do navegador, e preencha a tabela com a mensagem
de cada cliente. -->

| Cliente | Certificado vencido | SAN errado |
|---|---|---|
| curl | | |
| `s_client` | | |
| Navegador | | |

## Correção

```bash
cd ..
./ca/emitir_servidor.sh
docker compose -f servidor/docker-compose.yml exec nginx nginx -s reload
```

## Reteste

```bash
curl -s -o /dev/null -w "%{http_code}\n" --cacert ca/raiz/raiz.crt https://intranet.rh-vertice.lab
openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt \
  -verify_hostname intranet.rh-vertice.lab -verify_return_error -brief </dev/null
```

<!-- Cole a saída do reteste. -->

## Conclusão

<!-- A hipótese se confirmou? Por quê? -->

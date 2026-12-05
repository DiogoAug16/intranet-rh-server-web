# Falha 4: versões antigas de TLS e suítes CBC

- Data e hora:
- Autor(es): Diogo Augusto e Lucas Ribeiro

## Evidência esperada pelo enunciado

`testssl.sh` antes e depois, e o servidor voltando a recusar tudo abaixo do TLS 1.3.

## Hipótese

Esperamos que, antes da injeção, o `testssl.sh` mostre só TLS 1.3, com as duas suítes
AES-GCM. Depois da injeção, ele deve mostrar TLS 1.0, 1.1 e 1.2 oferecidos e suítes CBC na
categoria das obsoletas, e o `s_client -tls1_2` deve conectar. Com o `nginx.conf` restaurado,
tudo abaixo do TLS 1.3 deve voltar a ser recusado.

## Antes da injeção

Rode a partir da raiz do repositório.

```bash
testssl.sh -p -s https://intranet.rh-vertice.lab
```

## Injeção

```bash
git switch -c falha-4
```

Em `servidor/nginx.conf`, troque a linha `ssl_protocols TLSv1.3;` por:

```nginx
ssl_protocols TLSv1 TLSv1.1 TLSv1.2 TLSv1.3;
ssl_ciphers ECDHE-ECDSA-AES128-SHA:ECDHE-ECDSA-AES256-SHA:@SECLEVEL=0;
```

```bash
docker compose -f servidor/docker-compose.yml exec nginx nginx -s reload
testssl.sh -p -s https://intranet.rh-vertice.lab
openssl s_client -connect intranet.rh-vertice.lab:443 -tls1_2 -brief </dev/null
```

## Evidência

<!-- Cole o resumo do testssl.sh antes e depois (protocolos e categorias de suítes) e a saída do s_client. -->

## Correção

```bash
git restore --source=main servidor/nginx.conf
docker compose -f servidor/docker-compose.yml exec nginx nginx -s reload
```

## Reteste

```bash
testssl.sh -p -s https://intranet.rh-vertice.lab
openssl s_client -connect intranet.rh-vertice.lab:443 -tls1_2 </dev/null   # tem que falhar
```

<!-- Cole a saída do reteste. -->

## Conclusão

<!-- A hipótese se confirmou? Por quê? -->

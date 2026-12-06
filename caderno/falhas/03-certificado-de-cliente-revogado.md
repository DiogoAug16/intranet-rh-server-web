# Falha 3: certificado de cliente revogado

- Data e hora: 05/12/2026, 19:29 (revogação) e 19:37 (reteste)
- Autor(es): Diogo Augusto e Lucas Ribeiro

## Evidência esperada pelo enunciado

`/admin` rejeitado e o tempo entre revogar e rejeitar.

## Hipótese

Esperamos que o `/admin` continue respondendo 200 até o nginx recarregar e passe a responder
400 logo depois, porque o nginx só lê a CRL nova no reload. O tempo até a rejeição deve ficar em
poucos segundos, somando a geração da CRL, a digitação da senha da intermediária e o reload.
Algumas requisições feitas durante o reload ainda podem receber 200, porque os workers antigos
usam a CRL anterior até terminar.

## Injeção

Para rodar a falha inteira (injeção, evidência, correção e reteste) e gravar a saída em
`caderno/falhas/saidas/`: `./scripts/falhas.sh 3`. Os comandos abaixo são os mesmos, um a um.

Rode de dentro de `ca/`, numa branch da falha. Deixe o laço rodando num terminal:

```bash
git switch -c falha-3
cd ca
URL=https://intranet.rh-vertice.lab
while true; do
  echo "$(date +%T) $(curl -s -o /dev/null -w '%{http_code}' --cacert raiz/raiz.crt \
    --cert clientes/admin.crt --key clientes/admin.key $URL/admin)"
  sleep 0.2
done
```

Em outro terminal, também dentro de `ca/`, revogue o certificado do admin (pede a senha da intermediária):

```bash
./revogar.sh clientes/admin.crt
```

## Evidência

Saída do `revogar.sh` e trechos do log do nginx no mesmo intervalo
(`saidas/falha-03-20261205-192928.txt`). O log do nginx está em UTC: 23:29 UTC são 19:29 no fuso
da máquina. `[...]` marca linhas omitidas.

```text
$ ./revogar.sh clientes/admin.crt
[...]
Revoking Certificate C112FA10AC62FFFBFC77BCFE3912E9CC.
Database updated
[...]
CRL publicada às 19:29:28
[...]
```

O nginx recarregou às 19:31:11 (`docker compose exec nginx nginx -s reload`), com o laço ainda
rodando:

```text
192.168.148.1 - - [05/Dec/2026:23:29:00 +0000] "GET /admin HTTP/1.1" 200 1668 "-" "curl/8.7.1" "-"
[...]
192.168.148.1 - - [05/Dec/2026:23:31:11 +0000] "GET /admin HTTP/1.1" 200 1668 "-" "curl/8.7.1" "-"
2026/12/05 23:31:11 [notice] 1#1: signal 1 (SIGHUP) received from 282, reconfiguring
192.168.148.1 - - [05/Dec/2026:23:31:11 +0000] "GET /admin HTTP/1.1" 400 208 "-" "curl/8.7.1" "-"
192.168.148.1 - - [05/Dec/2026:23:31:11 +0000] "GET /admin HTTP/1.1" 400 208 "-" "curl/8.7.1" "-"
[...]
```

Entre o início do laço e o reload, o nginx respondeu 534 vezes com 200 e nenhuma com 400. Depois
do reload, respondeu só 400.

| Momento | Hora |
|---|---|
| Certificado revogado e CRL publicada | 19:29:28 |
| nginx recarregado | 19:31:11 |
| Último 200 | 19:31:11, antes do reload |
| Primeiro 400 | 19:31:11, logo depois do reload |
| Tempo da revogação até a rejeição | 1 min 43 s |
| Tempo do reload até a rejeição | Menos de 1 s |

## Correção

O admin recebe um certificado novo. Antes de emitir, guardamos uma cópia do revogado para o
reteste. O `emitir_cliente.sh` pede a senha da intermediária e uma senha nova para o `.p12`.

```bash
cp clientes/admin.crt clientes/admin-revogado.crt
cp clientes/admin.key clientes/admin-revogado.key
./emitir_cliente.sh admin
```

No navegador, o `admin.p12` revogado sai e entra o `clientes/admin.p12` novo.

## Reteste

```bash
URL=https://intranet.rh-vertice.lab
# Certificado novo: 200
curl -s -o /dev/null -w "%{http_code}\n" --cacert raiz/raiz.crt \
  --cert clientes/admin.crt --key clientes/admin.key $URL/admin
# Certificado revogado: continua recusado
curl -s -o /dev/null -w "%{http_code}\n" --cacert raiz/raiz.crt \
  --cert clientes/admin-revogado.crt --key clientes/admin-revogado.key $URL/admin
```

Saída de `saidas/falha-03-reteste-20261205-193757.txt`, sem edição:

```text
$ openssl x509 -in clientes/admin.crt -noout -serial -dates
serial=C112FA10AC62FFFBFC77BCFE3912E9D0
notBefore=Dec  5 23:37:31 2026 GMT
notAfter=Feb  3 23:37:31 2027 GMT

$ curl -s -o /dev/null -w "%{http_code}\n" --cacert raiz/raiz.crt --cert clientes/admin.crt --key clientes/admin.key https://intranet.rh-vertice.lab/admin
200

$ curl -s -o /dev/null -w "%{http_code}\n" --cacert raiz/raiz.crt --cert clientes/admin-revogado.crt --key clientes/admin-revogado.key https://intranet.rh-vertice.lab/admin
400

$ openssl crl -in intermediaria/crl.pem -noout -text | grep -A1 "Serial Number: C112FA10AC62FFFBFC77BCFE3912E9CC"
    Serial Number: C112FA10AC62FFFBFC77BCFE3912E9CC
        Revocation Date: Dec  5 23:29:22 2026 GMT
```

## Conclusão

A hipótese se confirmou na parte principal: o `/admin` respondeu 200 até o nginx recarregar e
passou a responder 400 no mesmo segundo do reload. O último 200 e o primeiro 400 aconteceram às
19:31:11, um de cada lado do `SIGHUP`. Não houve requisição com 200 depois do reload: os workers
antigos terminaram as que já estavam em andamento.

O tempo total foi de 1 min 43 s entre a revogação e a primeira recusa:

$$
\Delta t = 19{:}31{:}11 - 19{:}29{:}28 = 1 \text{ min } 43 \text{ s} = 103 \text{ s}
$$

A revogação valeu no banco da CA e na CRL às 19:29:28, mas o nginx só a aplicou quando leu o
arquivo novo, no reload. Durante
esse intervalo, quem tivesse o certificado revogado continuaria entrando no `/admin`: revogar não
basta, o servidor precisa ler a CRL nova. Os 103 s dependeram de quando rodamos o reload. Um cliente
que só baixa a CRL publicada por HTTP pode levar até os 7 dias do `Next Update` para ver a
revogação ([etapa 4](../etapas/04-crl.md)).

O certificado novo do admin tem outro número de série (`...E9D0`) e entrou no `/admin` com 200. O
revogado (`...E9CC`) continua na CRL e continua recusado com 400. A revogação vale para aquele
certificado, e não para a pessoa: o admin volta a entrar com um certificado novo, e o antigo,
mesmo que alguém o tenha copiado, não abre mais o `/admin`.

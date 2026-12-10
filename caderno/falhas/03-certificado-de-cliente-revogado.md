# Falha 3: certificado de cliente revogado

- Data e hora: 05/12/2026, 23:50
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
`caderno/falhas/saidas/`: `./scripts/falhas/03-certificado-de-cliente-revogado.sh`. Os comandos abaixo são os mesmos, um a um.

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

Saída de `./scripts/falhas/03-certificado-de-cliente-revogado.sh` (`saidas/falha-03-20261205-235050.txt`). O script roda o laço em
segundo plano, grava uma linha por requisição e revoga o certificado com o laço no ar. O
`revogar.sh` publica a CRL e recarrega o nginx em seguida. Os trechos abaixo vêm da saída sem
edição.

```text
$ openssl x509 -in clientes/admin.crt -noout -serial
serial=36F82BFD2B6C1F9BBDBA50B2AF7C9DC7

$ ./revogar.sh clientes/admin.crt
Using configuration from openssl.cnf
Revoking Certificate 36F82BFD2B6C1F9BBDBA50B2AF7C9DC7.
Database updated
Using configuration from openssl.cnf
CRL publicada às 23:50:53
nginx recarregado às 23:50:53
```

Respostas do laço, com a hora, os segundos desde 1970 e o status de cada requisição:

```text
$ awk "{print \$3}" $LACO | uniq -c
  14 200
  11 400

$ grep " 200$" $LACO | tail -1
23:50:53 1796529053 200

$ grep " 400$" $LACO | head -1
23:50:54 1796529054 400

Tempo entre o início da revogação e a primeira recusa: 1 s
```

O `uniq -c` mostra um bloco de 200 seguido de um bloco de 400, sem nenhum 200 depois do primeiro
400.

| Momento | Hora |
|---|---|
| Certificado revogado e CRL publicada | 23:50:53 |
| nginx recarregado | 23:50:53 |
| Último 200 | 23:50:53 |
| Primeiro 400 | 23:50:54 |
| Tempo da revogação até a rejeição | 1 s |

## Correção

O admin recebe um certificado novo. Antes de emitir, guardamos uma cópia do revogado para o
reteste. O `emitir_cliente.sh` pede a senha da intermediária e uma senha nova para o `.p12`.

```bash
cp clientes/admin.crt clientes/admin-revogado.crt
cp clientes/admin.key clientes/admin-revogado.key
./emitir_cliente.sh admin
```

No navegador, o `admin.p12` revogado sai e entra o `clientes/admin.p12` novo, como descrito em
[Trocar o certificado do admin depois da falha 3](../../docs/instalacao_e_uso.md#trocar-o-certificado-do-admin-depois-da-falha-3).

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

Saída da mesma execução, sem edição:

```text
$ openssl x509 -in clientes/admin.crt -noout -serial -dates
serial=36F82BFD2B6C1F9BBDBA50B2AF7C9DCB
notBefore=Dec  6 03:50:56 2026 GMT
notAfter=Feb  4 03:50:56 2027 GMT

$ curl -s -o /dev/null -w "%{http_code}\n" --cacert raiz/raiz.crt --cert clientes/admin.crt --key clientes/admin.key https://intranet.rh-vertice.lab/admin
200

$ curl -s -o /dev/null -w "%{http_code}\n" --cacert raiz/raiz.crt --cert clientes/admin-revogado.crt --key clientes/admin-revogado.key https://intranet.rh-vertice.lab/admin
400

$ openssl crl -in intermediaria/crl.pem -noout -text | grep -A1 'Serial Number: 36F82BFD2B6C1F9BBDBA50B2AF7C9DC7'
    Serial Number: 36F82BFD2B6C1F9BBDBA50B2AF7C9DC7
        Revocation Date: Dec  6 03:50:53 2026 GMT
```

## Conclusão

A hipótese se confirmou. O `/admin` respondeu 200 até o nginx recarregar e passou a responder 400
logo depois. O `revogar.sh` publicou a CRL e recarregou o nginx no mesmo segundo, 23:50:53, e a
primeira recusa veio às 23:50:54, 1 s depois.

O laço anota a hora com resolução de 1 s, então o tempo real fica entre 0 e 2 s. Nenhuma
requisição recebeu 200 depois do primeiro 400: os workers antigos terminaram as que já estavam em
andamento e os novos já leram a CRL nova.

O tempo curto vem do reload no próprio `revogar.sh`. A revogação vale no banco da CA e na CRL assim
que o `openssl ca` termina, mas o nginx só a aplica quando lê o arquivo novo. Sem o reload, quem
tivesse o certificado revogado continuaria entrando no `/admin`: revogar não basta, o servidor
precisa ler a CRL nova. Um cliente que só baixa a CRL publicada por HTTP pode levar até os 7 dias
do `Next Update` para ver a revogação ([etapa 4](../etapas/04-crl.md)). A Figura 2 da etapa 4
mostra a consulta à CRL passo a passo; aqui, quem consulta é o nginx, e o certificado conferido é
o do admin.

A Figura 1 mostra os dois momentos do laço. Antes do reload, o nginx confere o certificado do
admin com a CRL que tem em memória, onde o número de série `...9DC7` ainda não aparece, e libera o
`/admin`. Depois do reload, ele lê o `crl.pem` novo, encontra o número de série na lista e recusa
com 400.

![Duas linhas: antes do reload, o admin pede /admin com o certificado ...9DC7 e o nginx, com a CRL antiga em memória, responde 200; depois do reload, o nginx lê o crl.pem novo, encontra ...9DC7 na lista e responde 400](img/falha-03-crl-reload.png)

*Figura 1: o mesmo pedido ao `/admin` antes e depois do reload do nginx, com os horários desta
falha.*

O certificado novo do admin tem outro número de série (`...9DCB`) e entrou no `/admin` com 200. O
revogado (`...9DC7`) continua na CRL e continua recusado com 400. A revogação vale para aquele
certificado, e não para a pessoa: o admin volta a entrar com um certificado novo, e o antigo,
mesmo que alguém o tenha copiado, não abre mais o `/admin`.

A Figura 2 mostra a mesma recusa no navegador. Com o certificado revogado no chaveiro, o `/admin`
abre a página de erro do nginx: ele achou o número de série na CRL e recusou o certificado antes
de repassar o pedido à app. A captura é de uma execução posterior desta falha, com outro
certificado revogado (`...57F5`), e a resposta é a mesma.

![Página de erro do nginx no navegador: 400 Bad Request, The SSL certificate error](img/falha-03-navegador-revogado.png)

*Figura 2: o `/admin` aberto no navegador com o certificado revogado do admin. "The SSL certificate
error" é a mensagem do nginx para um certificado de cliente recusado.*

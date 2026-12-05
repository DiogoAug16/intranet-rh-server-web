# Falha 3: certificado de cliente revogado

- Data e hora:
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

<!-- Cole o trecho do laço em volta da revogação e a saída do revogar.sh. -->

| Momento | Hora |
|---|---|
| CRL publicada | |
| nginx recarregado | |
| Primeiro código diferente de 200 | |
| Tempo até a rejeição | |

## Correção

O admin recebe um certificado novo. Guarde uma cópia do revogado para o reteste antes de emitir.

```bash
cp clientes/admin.crt clientes/admin-revogado.crt
cp clientes/admin.key clientes/admin-revogado.key
./emitir_cliente.sh admin
```

Importe o `clientes/admin.p12` novo no navegador.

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

<!-- Cole a saída do reteste. -->

## Conclusão

<!-- A hipótese se confirmou? Por quê? -->

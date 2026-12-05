# Etapa 4: CRL

- Data e hora: 05/12/2026, 00:14
- Autor(es): Diogo Augusto e Lucas Ribeiro

## Objetivo

Poder invalidar um certificado antes do vencimento, por exemplo o de um administrador
desligado ou o de uma chave vazada.

## O que a verificação precisa mostrar

- `openssl crl -text` listando o certificado revogado.

## Hipótese

Esperamos que o número de série do certificado descartável apareça na CRL da intermediária,
com a data da revogação, e que o `openssl verify -crl_check` passe a recusar esse certificado com
`certificate revoked`. A CRL publicada por HTTP deve ter o `nextUpdate` 7 dias depois do
`lastUpdate`.

## Comandos

Para rodar a etapa, conferir a verificação e gravar a saída em `caderno/etapas/saidas/`:
`./scripts/etapas.sh 4`.

Rode a partir da raiz do repositório.

```bash
# Certificado descartável, só para o teste
./ca/emitir_cliente.sh descartavel
openssl x509 -in ca/clientes/descartavel.crt -noout -serial

# Revoga e gera a CRL nova (pede a senha da intermediária)
./ca/revogar.sh clientes/descartavel.crt

# A CRL lista o número de série revogado
openssl crl -in ca/intermediaria/crl.pem -noout -text

# O OpenSSL recusa o certificado quando consulta a CRL
openssl verify -crl_check -CAfile ca/raiz/raiz.crt -untrusted ca/intermediaria/intermediaria.crt \
  -CRLfile ca/intermediaria/crl.pem ca/clientes/descartavel.crt

# Depois da etapa 5 (nginx no ar): a CRL publicada por HTTP
curl -s http://intranet.rh-vertice.lab/crl/intermediaria.crl | openssl crl -inform DER -noout -issuer -lastupdate -nextupdate
```

## Evidência

Saída de `./scripts/etapas.sh 4`. Os trechos abaixo vêm da saída sem edição; `[...]`
marca linhas omitidas.

```text
$ openssl x509 -in ca/clientes/descartavel.crt -noout -serial
serial=ED03EA18475628D9BA9A6C8AE1322442

$ ./ca/revogar.sh clientes/descartavel.crt
Using configuration from openssl.cnf
Revoking Certificate ED03EA18475628D9BA9A6C8AE1322442.
Database updated
Using configuration from openssl.cnf
CRL publicada às 00:14:49
2026/12/05 04:14:49 [notice] 70#70: signal process started
nginx recarregado às 00:14:49

$ openssl crl -in ca/intermediaria/crl.pem -noout -text
    Issuer: O=RH Vertice, CN=RH Vertice Intermediaria
    Last Update: Dec  5 04:14:49 2026 GMT
    Next Update: Dec 12 04:14:49 2026 GMT
Revoked Certificates:
    Serial Number: ED03EA18475628D9BA9A6C8AE132243D
        Revocation Date: Dec  5 03:55:50 2026 GMT
    Serial Number: ED03EA18475628D9BA9A6C8AE132243E
        Revocation Date: Dec  5 03:58:38 2026 GMT
    Serial Number: ED03EA18475628D9BA9A6C8AE1322441
        Revocation Date: Dec  5 04:14:37 2026 GMT
    Serial Number: ED03EA18475628D9BA9A6C8AE1322442
        Revocation Date: Dec  5 04:14:49 2026 GMT
[...]

$ openssl verify -crl_check -CAfile ca/raiz/raiz.crt -untrusted ca/intermediaria/intermediaria.crt -CRLfile ca/intermediaria/crl.pem ca/clientes/descartavel.crt
O=RH Vertice, CN=descartavel
error 23 at 0 depth lookup: certificate revoked
error ca/clientes/descartavel.crt: verification failed
```

Verificação automática do `etapas.sh`:

```text
== Verificação da etapa 4 ==
  [ok]     openssl crl -text lista o descartável revogado (ED03EA18475628D9BA9A6C8AE1322442)
  [ok]     openssl verify recusa o descartável
  [ok]     CRL da intermediária vale 7 dias
  [ok]     certificados apontam a CRL no CRL Distribution Points

Etapa 4 concluída: a verificação passou.
```

## Justificativa do intervalo de atualização

A CRL da intermediária vale 7 dias (`default_crl_days = 7` em `ca/openssl.cnf`). Quem baixa a
CRL publicada pode continuar aceitando um certificado revogado até a próxima atualização, então um
intervalo menor encurta essa janela. Em troca, a CA precisa assinar e publicar uma lista nova com
mais frequência, e cada assinatura pede a senha da intermediária. Com um intervalo de meses, um
certificado vazado continuaria aceito por tempo demais.

No nosso servidor, o nginx consulta o arquivo local e aplica a revogação assim que recarrega. Por
outro lado, quando a CRL vence, o nginx recusa todos os certificados de cliente, então rodar o
`./ca/gerar_crl.sh` toda semana precisa fazer parte da rotina.

## Conclusão

A hipótese se confirmou. O número de série do descartável (`...2442`) aparece na CRL com a data
da revogação, e o `openssl verify -crl_check` recusou o certificado com `certificate revoked`. O
`revogar.sh` publicou a CRL e recarregou o nginx no mesmo segundo. A CRL vale 7 dias
(`nextUpdate` uma semana depois do `lastUpdate`), como definimos no `openssl.cnf`, e o servidor e
os clientes apontam para ela na extensão CRL Distribution Points.

A CRL lista quatro números de série porque cada execução desta etapa emite e revoga um descartável
novo, e os de execuções anteriores continuam revogados. A publicação por HTTP aparece na etapa 5,
quando o nginx já está no ar.


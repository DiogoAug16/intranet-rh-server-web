# Etapa 4: CRL

- Data e hora: 05/12/2026, 23:45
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
`./scripts/etapas/04-crl.sh`.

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

Saída de `./scripts/etapas/04-crl.sh` (`saidas/etapa-04-20261205-234520.txt`). Os trechos abaixo vêm da saída sem edição; `[...]`
marca linhas omitidas.

```text
$ openssl x509 -in ca/clientes/descartavel.crt -noout -serial
serial=36F82BFD2B6C1F9BBDBA50B2AF7C9DC8

$ ./ca/revogar.sh clientes/descartavel.crt
Using configuration from openssl.cnf
Revoking Certificate 36F82BFD2B6C1F9BBDBA50B2AF7C9DC8.
Database updated
Using configuration from openssl.cnf
CRL publicada às 23:45:21
O reload do nginx falhou. Se ele estiver no ar, rode: docker compose exec nginx nginx -s reload

$ openssl crl -in ca/intermediaria/crl.pem -noout -text
    Issuer: O=RH Vertice, CN=RH Vertice Intermediaria
    Last Update: Dec  6 03:45:21 2026 GMT
    Next Update: Dec 13 03:45:21 2026 GMT
Revoked Certificates:
    Serial Number: 36F82BFD2B6C1F9BBDBA50B2AF7C9DC8
        Revocation Date: Dec  6 03:45:21 2026 GMT
[...]

$ openssl verify -crl_check -CAfile ca/raiz/raiz.crt -untrusted ca/intermediaria/intermediaria.crt -CRLfile ca/intermediaria/crl.pem ca/clientes/descartavel.crt
O=RH Vertice, CN=descartavel
error 23 at 0 depth lookup: certificate revoked
error ca/clientes/descartavel.crt: verification failed
```

Verificação automática do script da etapa:

```text
== Verificação da etapa 4 ==
  [ok]     openssl crl -text lista o descartável revogado (36F82BFD2B6C1F9BBDBA50B2AF7C9DC8)
  [ok]     openssl verify recusa o descartável
  [ok]     CRL da intermediária vale 7 dias
  [ok]     certificados apontam a CRL no CRL Distribution Points

Etapa 4 concluída: a verificação passou.
```

## Conclusão

A hipótese se confirmou. O número de série do descartável (`...9DC8`) aparece na CRL com a data
da revogação, e o `openssl verify -crl_check` recusou o certificado com `certificate revoked`. A CRL
vale 7 dias (`Next Update` uma semana depois do `Last Update`), como definimos no `openssl.cnf`, e o
servidor e os clientes apontam para ela na extensão CRL Distribution Points.

O intervalo de 7 dias define quanto tempo um certificado revogado ainda passa num cliente que usa
a CRL publicada. Esse cliente guarda a lista até o `Next Update`. No pior caso, a revogação acontece
logo depois de uma publicação, e ele só a vê na seguinte, até 7 dias depois (o intervalo entre
`Last Update` e `Next Update`).

A Figura 1 mostra o que o `revogar.sh` faz, em quatro passos, com a CRL que saiu desta etapa.
Nesta execução, o reload do passo 4 falhou porque o nginx ainda não estava no ar; ele leu a CRL
nova quando subiu, na etapa 5.

![Quatro passos do revogar.sh: openssl ca -revoke marca o número de série, gerar_crl.sh gera a CRL válida por 7 dias, a CRL é publicada para o nginx e por HTTP, e o nginx recarrega; abaixo, a CRL com o número de série do descartavel e o openssl verify recusando com certificate revoked](img/etapa-04-revogacao.png)

*Figura 1: a revogação do certificado `descartavel` passo a passo.*

A Figura 2 mostra a consulta à CRL no caso mais comum, o do navegador conferindo um site. O
cliente recebe o certificado do servidor com o número de série (passos 1 e 2), baixa a CRL da CA
(3 e 4), procura o número de série na lista (5) e só conecta se ele não estiver lá (6). No
projeto, os papéis se invertem no `/admin`: quem confere é o nginx, e o certificado conferido é o
do cliente. O nginx não baixa a CRL a cada conexão; ele lê o arquivo `crl.pem` do disco, por isso
a revogação vale quando ele recarrega.

![Consulta à CRL em seis passos: o cliente pede a página, recebe o certificado com o número de série, pede a CRL à CA, recebe a lista, confere o certificado nela e conecta se ele não estiver revogado](img/etapa-04-crl.png)

*Figura 2: como funciona a CRL. "Client" é o cliente, "Server" o servidor e "Certificate
Authority" a CA. Passos: (1) o cliente pede a página ao servidor; (2) o servidor manda o
certificado, com um número de série único; (3) o navegador pede a lista à CA ou a quem publica a
CRL; (4) a CA manda a lista; (5) o navegador confere o certificado na CRL; (6) se ele não estiver
na lista, o navegador conecta. Fonte: SectigoStore, [What Is a CRL? A Certificate Revocation List
Explained](https://sectigostore.com/blog/what-is-a-crl-a-certificate-revocation-list-explained/).*

Um intervalo de 1 dia reduziria essa janela, mas obrigaria a CA a assinar uma lista nova todo dia,
com a senha da intermediária. Se a CRL vence sem ser renovada, o nginx passa a recusar todos os
certificados de cliente, até os válidos. Com 7 dias, a renovação é semanal e sobra folga para
rodar o `gerar_crl.sh` antes do vencimento. No nosso servidor, a janela real é menor: o nginx lê a
CRL do disco e aplica a revogação assim que recarrega, o que a falha 3 mediu. A CRL da raiz vale
180 dias porque a raiz fica guardada e só revogaria a intermediária, um evento raro.

O `revogar.sh` publicou a CRL, mas o reload falhou porque o nginx só sobe na etapa 5; o nginx lê a
CRL nova quando subir. Como a CA foi criada do zero nesta execução, a CRL lista só esse descartável. A
publicação por HTTP aparece na etapa 5, quando o nginx já está no ar.

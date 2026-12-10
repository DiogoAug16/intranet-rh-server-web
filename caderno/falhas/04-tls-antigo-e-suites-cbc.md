# Falha 4: versões antigas de TLS e suítes CBC

- Data e hora: 05/12/2026, 23:50
- Autor(es): Diogo Augusto e Lucas Ribeiro

## Evidência esperada pelo enunciado

`testssl.sh` antes e depois, e o servidor voltando a recusar tudo abaixo do TLS 1.3.

## Hipótese

Esperamos que, antes da injeção, o `testssl.sh` mostre só TLS 1.3, com as duas suítes
AES-GCM. Depois da injeção, ele deve mostrar TLS 1.0, 1.1 e 1.2 oferecidos e suítes CBC na
categoria das obsoletas, e o `s_client -tls1_2` deve conectar. Com o `nginx.conf` restaurado,
tudo abaixo do TLS 1.3 deve voltar a ser recusado.

## Antes da injeção

Para rodar a falha inteira (injeção, evidência, correção e reteste) e gravar a saída em
`caderno/falhas/saidas/`: `./scripts/falhas/04-tls-antigo-e-suites-cbc.sh`. Os comandos abaixo são os mesmos, um a um.

Rode a partir da raiz do repositório.

```bash
testssl.sh --quiet --color 0 -p -s https://intranet.rh-vertice.lab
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
docker compose exec nginx nginx -s reload
testssl.sh --quiet --color 0 -p -s https://intranet.rh-vertice.lab
openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt -tls1_2 -brief </dev/null
```

O `@SECLEVEL=0` é necessário porque o OpenSSL 3 recusa TLS 1.0 e 1.1 nos níveis de segurança
padrão, mesmo com os protocolos liberados no `ssl_protocols`.

## Evidência

Saída de `./scripts/falhas/04-tls-antigo-e-suites-cbc.sh` (`saidas/falha-04-20261205-235057.txt`). Os trechos abaixo vêm da saída sem edição; `[...]` marca
linhas omitidas.

Antes da injeção:

```text
 TLS 1      not offered
 TLS 1.1    not offered
 TLS 1.2    not offered
 TLS 1.3    offered (OK): final
[...]
 Obsoleted CBC ciphers (AES, ARIA etc.)            not offered
[...]
 Forward Secrecy strong encryption (AEAD ciphers)  offered (OK)
```

Depois da injeção:

```text
 TLS 1      offered (deprecated)
 TLS 1.1    offered (deprecated)
 TLS 1.2    offered (OK)
 TLS 1.3    offered (OK): final
[...]
 Obsoleted CBC ciphers (AES, ARIA etc.)            offered
[...]
 Forward Secrecy strong encryption (AEAD ciphers)  offered (OK)

$ openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt -tls1_2 -brief </dev/null
CONNECTION ESTABLISHED
Protocol version: TLSv1.2
Ciphersuite: ECDHE-ECDSA-AES256-SHA
[...]
Verification: OK
```

| | Antes | Depois da injeção |
|---|---|---|
| Protocolos oferecidos | TLS 1.3 | TLS 1.0, 1.1, 1.2 e 1.3 |
| Suítes CBC obsoletas | Não | Sim |
| `s_client -tls1_2` | Recusado | Conecta com `ECDHE-ECDSA-AES256-SHA` |

## Correção

```bash
git restore --source=main servidor/nginx.conf
docker compose up -d --force-recreate nginx
```

O `git restore` grava um arquivo novo no lugar do `nginx.conf`. Como o contêiner monta só esse
arquivo, ele continua vendo a versão antiga até ser recriado. Por isso a correção recria o
contêiner do nginx em vez de só recarregá-lo.

## Reteste

```bash
testssl.sh --quiet --color 0 -p -s https://intranet.rh-vertice.lab
openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt -tls1_2 </dev/null   # tem que falhar
```

Saída do reteste, no mesmo arquivo; `[...]` marca linhas omitidas:

```text
 TLS 1      not offered
 TLS 1.1    not offered
 TLS 1.2    not offered
 TLS 1.3    offered (OK): final
[...]
 Obsoleted CBC ciphers (AES, ARIA etc.)            not offered
[...]
$ openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile ca/raiz/raiz.crt -tls1_2 </dev/null
[...]
0063FD0A02000000:error:0A00042E:SSL routines:ssl3_read_bytes:tlsv1 alert protocol version:ssl/record/rec_layer_s3.c:910:SSL alert number 70
```

## Conclusão

A hipótese se confirmou. Antes da injeção, o `testssl.sh` encontrou só o TLS 1.3 e nenhuma suíte
CBC. Com duas linhas a mais no `nginx.conf`, o servidor passou a oferecer TLS 1.0 e 1.1, que o
`testssl.sh` marca como `deprecated`, e suítes CBC obsoletas, e o `s_client -tls1_2` conectou com
`ECDHE-ECDSA-AES256-SHA`. Com o `nginx.conf` restaurado, o servidor voltou a recusar tudo abaixo
do TLS 1.3: o `s_client -tls1_2` recebeu o alerta 70 (`protocol version`).

A suíte que o `s_client` negociou mostra o problema. `ECDHE-ECDSA-AES256-SHA` cifra com AES em
modo CBC e autentica com HMAC-SHA1 separado da cifra; as suítes CBC já foram alvo de ataques de
padding oracle, como o Lucky Thirteen. Nas suítes da ficha, o AES-GCM cifra e autentica junto
(AEAD), e o TLS 1.3 nem tem suítes CBC. Oferecer versões antigas também abre espaço para um
atacante forçar a negociação da versão mais fraca que os dois lados aceitam, por isso o servidor
só deve oferecer o TLS 1.3.

A configuração vale para todos os clientes de uma vez. Com as duas linhas da injeção, qualquer
cliente antigo passa a conseguir conectar com cifras fracas, sem nenhum aviso no servidor; só uma
varredura como a do `testssl.sh` mostra a diferença.

A Figura 1 resume a falha com o mesmo pedido do `s_client -tls1_2`. Com a injeção, o nginx aceita
o TLS 1.2 com uma suíte CBC, e o registro passa a depender do preenchimento e do HMAC-SHA1. Com a
correção, o nginx só fala TLS 1.3 e responde com o alerta 70.

![Duas linhas: com a injeção, o cliente pede TLS 1.2 com AES-CBC e o nginx aceita com ECDHE-ECDSA-AES256-SHA; com a correção, o mesmo pedido recebe o alerta 70, protocol version](img/falha-04-tls-antigo.png)

*Figura 1: o mesmo pedido de TLS 1.2 com AES-CBC antes e depois da correção, com a suíte e o
alerta desta falha.*

A Figura 2 mostra o modo CBC das suítes que a injeção liberou. Antes de cifrar, cada bloco de texto
claro $m_i$ entra num XOR com o bloco cifrado anterior, e o primeiro usa o IV, que segue junto como
$c_0$. O CBC só cifra e não tem tag. Nas suítes CBC do TLS antigo, a integridade vem de um HMAC-SHA1
calculado à parte, sobre o texto claro, antes do preenchimento (padding) e da cifragem. O receptor
precisa decifrar e conferir o preenchimento antes de conferir o HMAC, e diferenças de tempo ou de
erro nessas conferências vazam informação: é o que os ataques de padding oracle exploram. O GCM
confere a tag sobre o texto cifrado e recusa o registro inteiro se ela não bater (Figura 1 da
[etapa 8](../etapas/08-dados-em-repouso.md)).

![Diagrama do CBC: o IV e cada bloco cifrado entram em XOR com o próximo bloco de texto claro, antes de passar pela cifra de bloco F_k](img/falha-04-cbc.png)

*Figura 2: cifragem no modo CBC. $m_1, m_2, \ldots, m_t$ são os blocos de texto claro, $F_k$ a
cifra de bloco com a chave $k$ (o AES nas suítes da injeção) e $c_0, c_1, \ldots, c_t$ o texto
cifrado, com o IV em $c_0$. Slide do Prof. Marcelo Keese Albertini, disciplina de Segurança da Informação da FACOM/UFU, [aula 4b](https://www.facom.ufu.br/~albertini/2sem2023/seguranca/aulas/aula04b-nocoes-fortes.pdf), p. 19.*

A Figura 3 mostra o padding oracle num bloco. O atacante não tem a chave, mas pode trocar o IV (ou
o bloco cifrado anterior) e reenviar o registro ao servidor. Ele testa os 256 valores do último
byte até o servidor aceitar o preenchimento, o que só acontece quando o último byte decifrado vale
`01`. Na figura, isso aconteceu com `2e`. Como `2e` XOR `01` = `2f`, o atacante descobre o último
byte da saída da decifragem e, com o IV original, o último byte do texto claro. Repetindo byte a
byte, ele lê o bloco inteiro. Nas suítes da injeção, o HMAC-SHA1 vem antes do preenchimento, e a
diferença entre preenchimento aceito e recusado aparece no tipo de erro ou no tempo de resposta.

![Decifragem CBC de um bloco: o IV com o último byte trocado para 2e entra no XOR com a saída da decifragem, e o último byte do texto claro sai 01, um preenchimento válido](img/falha-04-padding-oracle.png)

*Figura 3: último quadro da animação do ataque de padding oracle a um bloco CBC. "initialization
vector" é o IV, "ciphertext block 1" o bloco cifrado, "DEC_key" a decifragem com a chave, a linha
do meio a saída da decifragem antes do XOR e "plaintext block 1" o bloco de texto claro; em verde,
o byte do IV que o atacante achou e o `01` do preenchimento válido. Fonte: Eli Sohl, NCC Group,
[Cryptopals: Exploiting CBC Padding Oracles](https://nccgroup.com/sg/research-blog/cryptopals-exploiting-cbc-padding-oracles).*

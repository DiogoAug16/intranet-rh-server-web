# Etapa 8: dados em repouso

- Data e hora: 05/12/2026, 23:50
- Autor(es): Diogo Augusto e Lucas Ribeiro

## Objetivo

Garantir que quem obtiver o disco do servidor não consiga ler nem alterar os arquivos sem ser
detectado.

## O que a verificação precisa mostrar

- Um byte alterado faz o download falhar.
- O conteúdo em disco é ilegível.

## Hipótese

Esperamos que o `.bin` não contenha o texto do contracheque (`grep -c` igual a 0), porque a app
grava só o conteúdo cifrado. Dois envios do mesmo arquivo devem gerar bytes diferentes no disco,
já que cada upload usa uma DEK e um nonce novos. O download do arquivo íntegro deve devolver o
texto original. Depois de inverter um bit do último byte, a tag do GCM não deve conferir e a app
deve recusar o download com status 500, mostrando a página de erro no lugar do conteúdo.

## Comandos

Para rodar a etapa, conferir a verificação e gravar a saída em `caderno/etapas/saidas/`:
`./scripts/etapas/08-dados-em-repouso.sh`.

Rode a partir da raiz do repositório, com o usuário `teste1` da etapa 6 já cadastrado.

```bash
URL=https://intranet.rh-vertice.lab
BIN=app/dados/arquivos/teste1/contracheque.txt.bin
curl -s -o /dev/null -c /tmp/sessao.txt --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=********" $URL/login
printf "Contracheque sintetico de teste1: 5000 reais" > /tmp/contracheque.txt

# Upload
curl -s -o /dev/null -w "upload: %{http_code}\n" -b /tmp/sessao.txt --cacert ca/raiz/raiz.crt \
  -F "arquivo=@/tmp/contracheque.txt" $URL/upload

# Conteúdo em disco ilegível
xxd $BIN | head -5
grep -c "Contracheque" $BIN   # 0 = o texto não aparece

# Mesmo arquivo enviado de novo: DEK e nonce novos, bytes diferentes no disco
cp $BIN /tmp/primeiro.bin
curl -s -o /dev/null -b /tmp/sessao.txt --cacert ca/raiz/raiz.crt -F "arquivo=@/tmp/contracheque.txt" $URL/upload
cmp /tmp/primeiro.bin $BIN

# Download íntegro
curl -s -b /tmp/sessao.txt --cacert ca/raiz/raiz.crt $URL/download/contracheque.txt

# Inverte um bit do último byte (parte da tag do GCM) e tenta baixar de novo
python3 -c "import sys; p = sys.argv[1]; b = bytearray(open(p, 'rb').read()); b[-1] ^= 1; open(p, 'wb').write(b)" $BIN
curl -s -w "\nstatus: %{http_code}\n" -b /tmp/sessao.txt --cacert ca/raiz/raiz.crt $URL/download/contracheque.txt \
  | grep -oE "Arquivo alterado[^<]*|status: [0-9]+"

# A chave mestra fica no app/.env, fora do Git
git check-ignore -v app/.env
```

## Evidência

Saída de `./scripts/etapas/08-dados-em-repouso.sh` (`saidas/etapa-08-20261205-235035.txt`). Os trechos abaixo vêm da saída sem edição; `[...]`
marca linhas omitidas.

```text
# BIN=app/dados/arquivos/teste1/contracheque.txt.bin

$ curl -s -o /dev/null -w "upload: %{http_code}\n" -b $SESSAO --cacert ca/raiz/raiz.crt -F "arquivo=@/tmp/contracheque.txt" $URL/upload
upload: 303

$ xxd $BIN | head -5
00000000: 33b3 3ea9 17ad b18b e37e 4799 8f02 5f33  3.>......~G..._3
00000010: 4cc0 a68b e9fb cd78 309d de40 5134 51fc  L......x0..@Q4Q.
00000020: 26e9 4cd8 6b98 eec5 f4de 36b0 2b04 6e34  &.L.k.....6.+.n4
00000030: 4fae bcf9 4089 c736 93e4 102f 7e16 a26a  O...@..6.../~..j
00000040: 5778 92cd fa31 de25 7d3b 3a6f 66e3 10b4  Wx...1.%};:of...

$ grep -c "Contracheque" $BIN
0

$ cmp /tmp/primeiro.bin $BIN
/tmp/primeiro.bin app/dados/arquivos/teste1/contracheque.txt.bin differ: char 1, line 1

$ curl -s -b $SESSAO --cacert ca/raiz/raiz.crt $URL/download/contracheque.txt; echo
Contracheque sintetico de teste1: 5000 reais

$ inverter_ultimo_bit $BIN

$ curl -s -w "\nstatus: %{http_code}\n" -b $SESSAO --cacert ca/raiz/raiz.crt $URL/download/contracheque.txt | grep -oE "Arquivo alterado[^<]*|status: [0-9]+"
Arquivo alterado ou corrompido, download bloqueado
status: 500

$ git check-ignore -v app/.env
.gitignore:4:.env	app/.env
```

Verificação automática do script da etapa:

```text
== Verificação da etapa 8 ==
  [ok]     conteúdo em disco ilegível
  [ok]     download do arquivo íntegro devolve o original
  [ok]     um byte alterado faz o download falhar
  [ok]     chave mestra fora do Git

Etapa 8 concluída: a verificação passou.
```

## Conclusão

A hipótese se confirmou. O upload respondeu 303, e o `.bin` gravado no disco só tem bytes sem
sentido: o `grep` não achou a palavra "Contracheque" (0 ocorrências). Dois envios do mesmo arquivo
geraram arquivos diferentes já no primeiro byte, porque cada upload sorteia uma DEK e nonces novos.

O tamanho do `.bin` bate com o formato da app
([`funcionamento.md`](../../docs/funcionamento.md#etapa-8-dados-em-repouso)). O GCM cifra em modo
contador, então o texto cifrado tem o mesmo tamanho do original, e a app acrescenta 88 bytes fixos:

$$
\underbrace{12}_{\text{nonce da DEK}} + \underbrace{48}_{\text{DEK cifrada + tag}} + \underbrace{12}_{\text{nonce do arquivo}} + \underbrace{16}_{\text{tag do arquivo}} = 88 \text{ bytes}
$$

O contracheque tem 44 bytes e virou um `.bin` de $44 + 88 = 132$; o arquivo da verificação tem 34 e
virou $34 + 88 = 122$. O `ls -l app/dados/arquivos/teste1/` mostra esses tamanhos.

A Figura 1 mostra esse formato byte a byte. A `CHAVE_MESTRA` cifra a DEK, e a DEK, sorteada a cada
upload, cifra o arquivo; cada cifragem leva o seu nonce e a sua tag.

![O .bin de 132 bytes: nonce da DEK, 12 bytes, DEK cifrada com tag, 48, cifradas com a CHAVE_MESTRA; nonce do arquivo, 12, contracheque cifrado, 44, e tag do arquivo, 16, cifrados com a DEK](img/etapa-08-arquivo-bin.png)

*Figura 1: o arquivo `.bin` do contracheque, com os 88 bytes fixos e os 44 do conteúdo.*

O download do arquivo íntegro devolveu o texto original. Depois de inverter um bit do último byte,
que faz parte da tag do GCM, a app recusou o download com status 500 e mostrou a página de erro
com "Arquivo alterado ou corrompido, download bloqueado", sem entregar nenhum byte do conteúdo. A
verificação repetiu o teste com outro arquivo e chegou ao mesmo resultado.

O GCM calcula a tag sobre o texto cifrado e, ao decifrar, recalcula e compara com a tag gravada.
O bit invertido mudou a tag gravada, e as duas deixaram de bater. Se o bit invertido estivesse no
texto cifrado, a tag recalculada mudaria e a comparação falharia do mesmo jeito.

Outras três figuras mostram o esquema da app. A Figura 2 é o AES-GCM como o NIST o define. Do nonce
("IV") sai o bloco inicial $J_0$; a partir dele, os contadores incrementados ("inc32") alimentam o
modo contador ("GCTR"), que cifra o texto claro $P$ e gera o texto cifrado $C$. Em seguida, $C$,
os dados associados $A$ e os tamanhos dos dois passam pelo GHASH, um cálculo com a chave $H$, que
o AES deriva cifrando um bloco de zeros. O resultado é cifrado com $J_0$ e vira a tag $T$. Como
a tag depende de cada bloco de $C$, inverter um bit em qualquer ponto do arquivo cifrado muda a
tag recalculada, e o download falha.

![Diagrama do GCM do NIST: IV vira J0, que passa por inc32 e GCTR para cifrar P em C; A, C e os tamanhos passam por GHASH com a chave H, e o resultado passa por GCTR e MSB para formar a tag T](img/etapa-08-gcm.png)

*Figura 2: cifragem autenticada no GCM. $P$ é o texto claro, $C$ o texto cifrado, $A$ os dados
associados (a app não usa), $0^v$ e $0^u$ os zeros de preenchimento, $[\mathrm{len}(A)]_{64}$ e
$[\mathrm{len}(C)]_{64}$ os tamanhos, "CIPH" o AES com a chave $K$, "MSB" o corte da tag no tamanho
pedido e $T$ a tag. Fonte: NIST,
[SP 800-38D](https://nvlpubs.nist.gov/nistpubs/Legacy/SP/nistspecialpublication800-38d.pdf),
Figura 3. Domínio público, como trabalho do governo dos EUA.*

As Figuras 3 e 4 mostram a cifragem em envelope como a documentação do Google Cloud a descreve. No
upload (Figura 3), a aplicação cifra os dados com a DEK, a KEK cifra a DEK ("wrapped DEK"), e o
armazenamento guarda os dados cifrados junto com a DEK cifrada. No download (Figura 4), a DEK
cifrada vai até a KEK, volta decifrada e decifra os dados. A app faz o mesmo, com uma diferença: a
KEK é a `CHAVE_MESTRA` do `app/.env`, dentro da própria app, enquanto no Google Cloud ela fica num
serviço à parte, o KMS, e nunca sai de lá.

![Upload na cifragem em envelope: a aplicação cifra os dados com a DEK, o armazenamento guarda os dados com a DEK cifrada, e a KEK fica no KMS](img/etapa-08-envelope-upload.png)

*Figura 3: upload na cifragem em envelope. "Application" é a aplicação, "Encrypt data chunk with
DEK" é cifrar os dados com a DEK, "Wrapped DEK" a DEK cifrada, "Storage system" o armazenamento e
"KEK stored in KMS" a chave mestra guardada no KMS. Fonte: Google Cloud,
[Envelope encryption](https://docs.cloud.google.com/kms/docs/envelope-encryption), licença
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).*

![Download na cifragem em envelope: o armazenamento pede ao KMS para decifrar a DEK, recebe a DEK decifrada e devolve os dados decifrados à aplicação](img/etapa-08-envelope-download.png)

*Figura 4: download na cifragem em envelope. "Request for data" é o pedido dos dados, "Request for
unwrapping DEK" o pedido para decifrar a DEK, "Return unwrapped DEK" a DEK decifrada devolvida, e
"Return decrypted data" os dados decifrados devolvidos. Mesma fonte e licença da Figura 3.*

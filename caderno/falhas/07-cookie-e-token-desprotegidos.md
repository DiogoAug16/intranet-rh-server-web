# Falha 7: cookie e token desprotegidos

- Data e hora: 05/12/2026, 23:51
- Autor(es): Diogo Augusto e Lucas Ribeiro

## Evidência esperada pelo enunciado

Cookie visível no Wireshark, e token alterado aceito sem HMAC e rejeitado com HMAC.

## Hipótese

Esperamos ver no Wireshark o POST do login com usuário e senha em texto claro e o
`Set-Cookie` com o token, porque o tráfego vai por HTTP. O cookie deve sair sem `Secure` e sem
`HttpOnly`. Sem a verificação do HMAC, a app deve aceitar o token em que trocamos `teste1` por
`teste2` e mostrar `Logado como teste2`. Depois da correção, o mesmo tipo de token forjado deve
ser rejeitado.

## Injeção

Para rodar a falha inteira (injeção, evidência, correção e reteste) e gravar a saída em
`caderno/falhas/saidas/`: `./scripts/falhas/07-cookie-e-token-desprotegidos.sh`. Os comandos abaixo são os mesmos, um a um.

Rode a partir da raiz do repositório.

```bash
git switch -c falha-7
```

Edite três pontos:

1. Em `app/rotas/contas.py`, tire `secure=True, httponly=True` do `set_cookie`.
2. Em `app/seguranca/sessao.py`, troque `return f"{corpo}.{assinar(corpo)}"` por `return f"{corpo}."` (token
   sem HMAC) e, em `ler_token`, comente as duas linhas do `if not hmac.compare_digest(...)`.
3. Em `compose.yaml`, adicione `ports: ["127.0.0.1:8080:5000"]` no serviço `app`, para
   servir a app por HTTP só na própria máquina. Com essa porta aberta, a app também aceita o
   cabeçalho `X-Cliente-DN` de qualquer um e libera o `/admin` sem certificado: feche-a na
   correção.

```bash
docker compose up -d --build
```

Num terminal, deixe o `tshark` (o Wireshark de linha de comando) gravando a porta 8080 na
interface loopback: `lo` no Linux, `lo0` no macOS, "Adapter for loopback traffic capture" no
Windows. No macOS, o `tshark` fica em `/Applications/Wireshark.app/Contents/MacOS/`.

```bash
tshark -i lo0 -f "tcp port 8080" -w caderno/falhas/saidas/falha-07.pcap
```

Em outro terminal, faça o login por HTTP e forje o token:

```bash
URL=http://127.0.0.1:8080

# Cookie sem Secure e sem HttpOnly
curl -s -D - -o /dev/null -c /tmp/sessao.txt -d "usuario=teste1&senha=********" $URL/login | grep -i set-cookie

# Token forjado aceito
FORJADO=$(python3 falhas/falha7_token.py "$(grep sessao /tmp/sessao.txt | awk '{print $NF}')" teste2 | tail -1 | awk '{print $NF}')
curl -s -b "sessao=$FORJADO" $URL/ | grep Logado
```

Pare o `tshark` com Ctrl+C e mostre a senha e o cookie em texto claro:

```bash
tshark -r caderno/falhas/saidas/falha-07.pcap -Y 'http.request.method == "POST" || http.set_cookie' \
  -T fields -e http.request.uri -e urlencoded-form.value -e http.set_cookie
```

No Wireshark, abrimos o `falha-07.pcap`, filtramos por `http` e selecionamos o `POST /login` e a
resposta `303 See Other`, que traz o `Set-Cookie`.

## Evidência

Saída de `./scripts/falhas/07-cookie-e-token-desprotegidos.sh` (`saidas/falha-07-20261205-235159.txt`). Os trechos abaixo vêm da
saída sem edição; `[...]` marca linhas omitidas. O `tshark` capturou 36 pacotes na porta 8080, em
`saidas/falha-07-20261205-235159.pcap`. A captura fica só na máquina e não vai para o Git, porque
guarda a senha e o cookie em texto claro; o que ela mostra está nos trechos e nas figuras abaixo.

Login por HTTP e token forjado:

```text
$ git diff --stat app/rotas/contas.py app/seguranca/sessao.py compose.yaml
 app/rotas/contas.py     | 2 +-
 app/seguranca/sessao.py | 6 +++---
 compose.yaml            | 1 +
 3 files changed, 5 insertions(+), 4 deletions(-)
[...]

$ curl -s -D - -o /dev/null -c $SESSAO -d "usuario=teste1&senha=********" http://127.0.0.1:8080/login | grep -i set-cookie
set-cookie: sessao="eyJ1c3VhcmlvIjogInRlc3RlMSIsICJleHAiOiAxNzk2NTMwOTI0fQ==."; Max-Age=1800; Path=/; SameSite=strict

$ python3 falhas/falha7_token.py "$TOKEN" teste2
Token original: {'usuario': 'teste1', 'exp': 1796530924}
Token forjado:  eyJ1c3VhcmlvIjogInRlc3RlMiIsICJleHAiOiAxNzk2NTMwOTI0fQ==.

$ curl -s -b "sessao=$TOKEN" http://127.0.0.1:8080/ | grep Logado
      <span class="perfil-nome">Logado como teste1</span>

$ curl -s -b "sessao=$FORJADO" http://127.0.0.1:8080/ | grep Logado
      <span class="perfil-nome">Logado como teste2</span>
```

O que o `tshark` leu da captura:

```text
$ tshark -r caderno/falhas/saidas/falha-07-20261205-235159.pcap -Y http
    5   0.000235     127.0.0.1 → 127.0.0.1    HTTP 239 POST /login HTTP/1.1  (application/x-www-form-urlencoded)
    7   0.531380 0.531145    127.0.0.1 → 127.0.0.1    HTTP 308 HTTP/1.1 303 See Other 
   17   0.801187 0.269807    127.0.0.1 → 127.0.0.1    HTTP 209 GET / HTTP/1.1 
   19   0.807616 0.006429    127.0.0.1 → 127.0.0.1    HTTP 2596 HTTP/1.1 200 OK  (text/html)
   29   0.813998 0.006382    127.0.0.1 → 127.0.0.1    HTTP 207 GET / HTTP/1.1 
   31   0.818973 0.004975    127.0.0.1 → 127.0.0.1    HTTP 2170 HTTP/1.1 200 OK  (text/html)

$ tshark -r caderno/falhas/saidas/falha-07-20261205-235159.pcap -Y 'http.request.method == "POST" || http.set_cookie' -T fields -e http.request.uri -e urlencoded-form.value -e http.set_cookie
/login	teste1,********	
/login		sessao="eyJ1c3VhcmlvIjogInRlc3RlMSIsICJleHAiOiAxNzk2NTMwOTI0fQ==."; Max-Age=1800; Path=/; SameSite=strict

$ tshark -r caderno/falhas/saidas/falha-07-20261205-235159.pcap -Y http.cookie -T fields -e http.request.uri -e http.cookie
/	sessao="eyJ1c3VhcmlvIjogInRlc3RlMSIsICJleHAiOiAxNzk2NTMwOTI0fQ==."
/	sessao=eyJ1c3VhcmlvIjogInRlc3RlMiIsICJleHAiOiAxNzk2NTMwOTI0fQ==.
```

No Wireshark, abrimos o mesmo `.pcap` com o filtro `http`, que deixa só os 6 pacotes HTTP
dos 36 capturados.

![Wireshark com o falha-07-20261205-235159.pcap filtrado por http, o pacote 5 (POST /login) selecionado e, no painel de bytes, o texto usuario=teste1&senha= seguido da senha, coberta por uma tarja](img/falha-07-wireshark-login.png)

*Figura 1: pacote 5, o `POST /login`, com o formulário em texto claro no painel de bytes. A tarja
cobre a senha, nos bytes em hexadecimal e no texto.*

![Wireshark com o pacote 7 (HTTP/1.1 303 See Other) selecionado e, no painel de bytes, a linha set-cookie: sessao="eyJ1c3VhcmlvIjogInRlc3RlMSIs..."; Max-Age=1800; Path=/; SameSite=strict](img/falha-07-wireshark-cookie.png)

*Figura 2: pacote 7, a resposta `303 See Other`, com o `Set-Cookie` da sessão no painel de bytes.*

No painel de bytes da Figura 1, as duas últimas linhas trazem `usuario=teste1&senha=********`,
o mesmo valor que o `tshark` extraiu do campo `urlencoded-form.value`. Na Figura 2, o painel mostra
`set-cookie: sessao="eyJ1c3VhcmlvIjogInRlc3RlMSIs...` seguido de `Max-Age=1800; Path=/;
SameSite=strict`, sem `Secure` e sem `HttpOnly`, como na saída do `curl`. A conexão vai da porta
63791 do cliente para a 8080 da app, sem TLS, então o Wireshark mostra o HTTP direto, sem precisar
de nenhuma chave.

| | Com a falha (HTTP, sem HMAC) |
|---|---|
| Senha no tráfego | Visível em texto claro no pacote 5 (mascarada aqui como `********`) |
| Cookie no tráfego | Visível no `Set-Cookie` (pacote 7) e no `Cookie` de cada `GET /` |
| Atributos do cookie | `Max-Age=1800; Path=/; SameSite=strict`, sem `Secure` e sem `HttpOnly` |
| Assinatura do token | Vazia: o token termina em `.` |
| Token com `teste2` no lugar de `teste1` | Aceito: `Logado como teste2` |

## Correção

```bash
git restore --source=main app/rotas/contas.py app/seguranca/sessao.py compose.yaml
docker compose up -d --build
```

## Reteste

```bash
URL=https://intranet.rh-vertice.lab

# Cookie com Secure e HttpOnly de novo
curl -s -D - -o /dev/null -c /tmp/sessao.txt --cacert ca/raiz/raiz.crt \
  -d "usuario=teste1&senha=********" $URL/login | grep -i set-cookie

# Token forjado rejeitado (0 = não está logado)
FORJADO=$(python3 falhas/falha7_token.py "$(grep sessao /tmp/sessao.txt | awk '{print $NF}')" teste2 | tail -1 | awk '{print $NF}')
curl -s -b "sessao=$FORJADO" --cacert ca/raiz/raiz.crt $URL/ | grep -c Logado

# A porta HTTP da app fechou de novo (tem que falhar)
curl -s http://127.0.0.1:8080/
```

Saída da mesma execução, sem edição:

```text
$ curl -s -D - -o /dev/null -c $SESSAO --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=********" $URL/login | grep -i set-cookie
set-cookie: sessao="eyJ1c3VhcmlvIjogInRlc3RlMSIsICJleHAiOiAxNzk2NTMwOTI5fQ==.a59133403947028d30ee0f040cf39a92a7d649a355e4f0072f659fe0bab026b8"; HttpOnly; Max-Age=1800; Path=/; SameSite=strict; Secure

$ python3 falhas/falha7_token.py "$TOKEN" teste2
Token original: {'usuario': 'teste1', 'exp': 1796530929}
Token forjado:  eyJ1c3VhcmlvIjogInRlc3RlMiIsICJleHAiOiAxNzk2NTMwOTI5fQ==.a59133403947028d30ee0f040cf39a92a7d649a355e4f0072f659fe0bab026b8

$ curl -s -b "sessao=$TOKEN" --cacert ca/raiz/raiz.crt $URL/ | grep Logado
      <span class="perfil-nome">Logado como teste1</span>

$ curl -s -b "sessao=$FORJADO" --cacert ca/raiz/raiz.crt $URL/ | grep -c Logado
0

$ curl -s -o /dev/null -w "%{http_code}\n" http://127.0.0.1:8080/; echo "saída do curl: $?"
000
saída do curl: 7
```

| | Com a falha | Depois da correção |
|---|---|---|
| Atributos do cookie | Sem `Secure` e sem `HttpOnly` | `HttpOnly` e `Secure` |
| Assinatura do token | Vazia | 64 dígitos hexadecimais (HMAC-SHA-256) |
| Token forjado com `teste2` | Aceito | Rejeitado (`grep -c` = 0) |
| Porta 8080 | Aberta em `127.0.0.1` | Fechada (`curl` sai com código 7) |

## Conclusão

A hipótese se confirmou. Com a app servida por HTTP, o Wireshark mostrou a senha do `teste1` e o
token de sessão em texto claro: o formulário no pacote 5, o `Set-Cookie` no pacote 7 e o cabeçalho
`Cookie` em cada `GET /` depois do login. O cookie saiu só com `Max-Age`, `Path` e `SameSite`. Sem a
verificação do HMAC, a app aceitou o token em que trocamos `teste1` por `teste2` e abriu a página
como `Logado como teste2`. Depois da correção, a app não reconheceu o mesmo tipo de token forjado, e
a página não mostrou nenhum `Logado como`.

Sem TLS, qualquer um no caminho entre o navegador e o servidor lê o tráfego. Aqui o caminho era a
interface de loopback; numa rede de verdade, bastaria estar no mesmo Wi-Fi. Quem copia o cookie entra como o usuário até o token expirar, sem
saber a senha. O `Secure` impede o navegador de mandar o cookie por HTTP, então ele não vaza nem se
alguém abrir um link `http://` para o site. O `HttpOnly` esconde o cookie do JavaScript da página, o
que tira dele um script injetado por XSS.

A Figura 3 mostra por que o cookie copiado basta. O usuário faz login (1) e o servidor entrega o
token (2), sem pedir a senha de novo nos próximos pedidos. O atacante apresenta a cópia (3), e o
servidor valida o token (4), porque ele é legítimo: foi o próprio servidor que o assinou. Os dois
entram (5). O HMAC não impede esse ataque, já que a assinatura do token copiado confere; o que
impede é o token não vazar, com TLS e o `Secure`, e vencer, com o `exp` que o servidor confere
dentro do token. O `Max-Age` só faz o navegador da vítima apagar o cookie; quem copiou o token
ignora esse atributo.

![Fluxo do roubo de sessão: o usuário se autentica e recebe o token; o atacante reapresenta a cópia, o servidor valida o token e libera o acesso aos dois](img/falha-07-token-roubado.png)

*Figura 3: como o token de sessão vira a identidade do usuário. "Authenticate" é a autenticação
("Password + MFA", senha e segundo fator; na app, só a senha), "Token issued" o token entregue
("Server stops asking", o servidor para de pedir a senha), "Replay" a reapresentação da cópia
roubada ("Presents stolen copy"), "Server validates the token" a validação, e "Access granted to
both" o acesso liberado aos dois ("Possession of the token = identity", ter o token é ser o
usuário). Fonte: Sysdig, [Session Hijacking: How It Works and How to Stop It](https://www.sysdig.com/learn-cloud-native/session-hijacking).*

O token é um JSON em base64, que é só uma codificação: `eyJ1c3VhcmlvIjogInRlc3RlMSIs...` decodifica
para `{"usuario": "teste1", "exp": 1796530924}`. Qualquer um troca o usuário e codifica de novo, e o
`falha7_token.py` fez isso. A assinatura é o que impede a troca. No login, a app calcula o
HMAC-SHA-256 do corpo com a chave `CHAVE_SESSAO`, do `.env`, e põe o resultado depois do ponto. A
cada requisição, recalcula o HMAC sobre o corpo que chegou e compara com a assinatura do cookie.

No reteste, o token forjado manteve a tag do `teste1`, mas o corpo passou a dizer `teste2`. A tag
recalculada sobre o corpo novo não conferiu com a antiga, e a app tratou o pedido como sem sessão.
Para gerar a tag certa do `teste2`, o atacante precisaria da chave, que não sai do servidor. A
comparação usa `hmac.compare_digest`, que leva o mesmo tempo onde quer que as tags difiram.

Abrir a porta 8080 também desligou o mTLS do `/admin`, porque a app confia no cabeçalho
`X-Cliente-DN` que só o nginx deveria preencher. A correção fechou a porta, e o `curl` do reteste
saiu com o código 7 (não conseguiu conectar).

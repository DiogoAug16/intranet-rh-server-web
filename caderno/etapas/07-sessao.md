# Etapa 7: sessão

- Data e hora: 05/12/2026, 23:50
- Autor(es): Diogo Augusto e Lucas Ribeiro

## Objetivo

Impedir que alguém roube o cookie ou altere o token sem que o servidor perceba.

## O que a verificação precisa mostrar

- Um token alterado é rejeitado.
- Os atributos do cookie aparecem no navegador.

## Hipótese

Esperamos que o `Set-Cookie` traga `Secure`, `HttpOnly`, `SameSite=strict` e
`Max-Age=1800`, e que a linha do arquivo de cookies comece com `#HttpOnly_`. O token válido deve
mostrar `Logado como teste1`. No token forjado, trocamos `teste1` por `teste2` e mantemos a
assinatura antiga; o HMAC recalculado não vai conferir, então a app deve tratar a requisição como
deslogada e o `grep -c Logado` deve dar 0.

## Comandos

Para rodar a etapa, conferir a verificação e gravar a saída em `caderno/etapas/saidas/`:
`./scripts/etapas.sh 7`.

Rode a partir da raiz do repositório, com o usuário `teste1` da etapa 6 já cadastrado.

```bash
URL=https://intranet.rh-vertice.lab

# Atributos do cookie na resposta do login
curl -s -D - -o /dev/null --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=********" $URL/login | grep -i set-cookie

# Login guardando o cookie num arquivo; a linha começa com #HttpOnly_
curl -s -o /dev/null -c /tmp/sessao.txt --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=********" $URL/login
grep sessao /tmp/sessao.txt

# Token válido: a página mostra o usuário logado
curl -s -b /tmp/sessao.txt --cacert ca/raiz/raiz.crt $URL/ | grep Logado

# Token alterado: troca o usuário e mantém a assinatura
FORJADO=$(python3 falhas/falha7_token.py "$(grep sessao /tmp/sessao.txt | awk '{print $NF}')" teste2 | tail -1 | awk '{print $NF}')
curl -s -b "sessao=$FORJADO" --cacert ca/raiz/raiz.crt $URL/ | grep -c Logado   # 0 = rejeitado

# A chave do HMAC fica no app/.env, fora do Git
git check-ignore -v app/.env
```

No navegador, fizemos login e conferimos o cookie `sessao` e seus atributos nas ferramentas de
desenvolvedor (F12 → Aplicativo → Cookies).

## Evidência

### No terminal

Saída de `./scripts/etapas.sh 7` (`saidas/etapa-07-20261205-235033.txt`). Os trechos abaixo vêm da saída sem edição; `[...]`
marca linhas omitidas.

```text
$ curl -s -D - -o /dev/null --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=********" $URL/login | grep -i set-cookie
set-cookie: sessao="eyJ1c3VhcmlvIjogInRlc3RlMSIsICJleHAiOiAxNzk2NTMwODMzfQ==.0d8d8a62b665679fdf784876285f6e4dcd28d28c3e21297c6a70e20ef1aad243"; HttpOnly; Max-Age=1800; Path=/; SameSite=strict; Secure

$ grep sessao $SESSAO
#HttpOnly_intranet.rh-vertice.lab	FALSE	/	TRUE	1796530834	sessao	"eyJ1c3VhcmlvIjogInRlc3RlMSIsICJleHAiOiAxNzk2NTMwODM0fQ==.83152350071313932fdd9984b16ec14d8fc23501baabfd01faf52e4dd5a35b8d"

$ curl -s -b $SESSAO --cacert ca/raiz/raiz.crt $URL/ | grep Logado
      <span class="perfil-nome">Logado como teste1</span>

$ python3 falhas/falha7_token.py "$(grep sessao $SESSAO | awk "{print \$NF}")" teste2 | tee $SESSAO.token
Token original: {'usuario': 'teste1', 'exp': 1796530834}
Token forjado:  eyJ1c3VhcmlvIjogInRlc3RlMiIsICJleHAiOiAxNzk2NTMwODM0fQ==.83152350071313932fdd9984b16ec14d8fc23501baabfd01faf52e4dd5a35b8d

$ curl -s -b "sessao=$FORJADO" --cacert ca/raiz/raiz.crt $URL/ | grep -c Logado
0

$ git check-ignore -v app/.env
.gitignore:4:.env	app/.env
```

Verificação automática do `etapas.sh`:

```text
== Verificação da etapa 7 ==
  [ok]     cookie com Secure, HttpOnly, SameSite e expiração
  [ok]     token válido aceito
  [ok]     token alterado rejeitado
  [ok]     chave do HMAC fora do Git

Etapa 7 concluída: a verificação passou.
```

### No navegador

Fizemos login como `teste` no navegador e abrimos F12 → Aplicativo → Cookies →
`https://intranet.rh-vertice.lab`.

![Ferramentas de desenvolvedor do navegador com o cookie sessao: HttpOnly e Seguro marcados, SameSite Strict e data de expiração](img/etapa-07-cookie-devtools.png)

*Figura 1: cookie `sessao` nas ferramentas de desenvolvedor do navegador, com o valor completo no
painel de baixo.*

Cada coluna da captura corresponde a um atributo que a app definiu no `Set-Cookie`:

| Coluna no navegador | Valor na captura | O que o atributo faz |
|---|---|---|
| Domínio | `intranet.rh-vertice.lab` | A app não define `Domain`, então o cookie vale só para esse host |
| Caminho | `/` | O navegador envia o cookie em todas as rotas do site |
| Expira | `2026-...` (a coluna corta o resto) | O `Max-Age=1800` vira uma data: 30 minutos depois do login |
| HttpOnly | marcado | O JavaScript da página não lê o cookie em `document.cookie`; um XSS não consegue roubá-lo |
| Seguro | marcado | O navegador só envia o cookie por HTTPS, então ele não passa em texto claro na rede |
| SameSite | `Strict` | O navegador não envia o cookie em requisições que outro site iniciou, o que barra CSRF |
| Tamanho | 123 | Bytes do nome mais os do valor |

O painel de baixo mostra o token inteiro. O corpo, antes do ponto, é Base64 e não está cifrado:
qualquer pessoa que veja o cookie consegue decodificá-lo.

```text
eyJ1c3VhcmlvIjogInRlc3RlIiwgImV4cCI6IDE3OTY0NjY3ODF9  →  {"usuario": "teste", "exp": 1796466781}
```

O `exp` é o instante em que o token vence, em segundos desde 1970: 05/12/2026 às 06:33:01 no fuso
da máquina (UTC−4), 30 minutos depois do login. A parte depois do ponto é a assinatura HMAC-SHA-256
do corpo, feita com a chave $k$ (`CHAVE_SESSAO`), que só o servidor conhece:

$$
\text{token} = \underbrace{\mathrm{Base64}(\text{JSON})}_{\text{corpo}} \;\|\; \text{.} \;\|\; \mathrm{HMAC\text{-}SHA\text{-}256}_k(\text{corpo})
\qquad
\text{exp} = t_{\text{login}} + 1800 \text{ s}
$$
 O token não esconde o conteúdo; ele
garante que o conteúdo não mudou. Quem altera o corpo sem a chave não consegue calcular a assinatura
nova, e é isso que o token forjado do terminal mostra.

Para conferir a captura, recalculamos o HMAC do corpo da Figura 1 dentro do contêiner da app, que
recebe a chave do `app/.env`, sem mostrar a chave na tela. O resultado é igual à assinatura que o
navegador mostra:

```text
$ docker compose exec app python -c "import hmac, hashlib; from config import CHAVE_SESSAO; print(hmac.new(CHAVE_SESSAO, b'eyJ1c3VhcmlvIjogInRlc3RlIiwgImV4cCI6IDE3OTY0NjY3ODF9', hashlib.sha256).hexdigest() == '3b8259d65488eeba0e0c32e69ab3ced910f936d80b47c615186e364b694c6a2d')"
True
```

O tamanho de 123 bytes é a soma do nome `sessao` com o valor: o corpo em Base64, o ponto e os 64
dígitos hexadecimais da assinatura (256 bits).

$$
\underbrace{6}_{\text{sessao}} + \underbrace{52}_{\text{corpo}} + \underbrace{1}_{\text{ponto}} + \underbrace{64}_{\text{HMAC}} = 123 \text{ bytes}
$$

No terminal, o token de `teste1` aparece entre aspas e com `==` no fim do corpo. Com um caractere a
mais no nome, o JSON tem 40 bytes, que não é múltiplo de 3, e o Base64 completa o último bloco com
`=`. O Python põe entre aspas os valores de cookie que têm `=`. Com 39 bytes não sobra
complemento, então o valor da Figura 1 aparece sem aspas.

## Conclusão

A hipótese se confirmou. O `Set-Cookie` saiu com `HttpOnly`, `Max-Age=1800`, `SameSite=strict` e
`Secure`, e o arquivo de cookies marcou a linha com `#HttpOnly_`. O token válido abriu a página
como `teste1`. No navegador, as ferramentas de desenvolvedor mostram o cookie `sessao` com HttpOnly e
Seguro marcados, SameSite `Strict` e data de expiração (Figura 1). O token da captura decodifica
para o usuário `teste` com vencimento 30 minutos depois do login, e a assinatura dele confere com
a chave da app.

Os dois logins da etapa deram tokens diferentes, porque o `exp` mudou um segundo
(`1796530833` e `1796530834`) e, com ele, o HMAC. No token forjado, o corpo mudou de `teste1` para
`teste2` e a assinatura ficou igual à original (`83152350...5b8d`). A app recalculou o HMAC do corpo novo, o resultado não bateu com a assinatura
e o `grep -c Logado` deu 0: a requisição foi tratada como deslogada. A chave do HMAC fica no
`app/.env`, que o `.gitignore` bloqueia.


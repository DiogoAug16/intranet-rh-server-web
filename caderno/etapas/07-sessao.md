# Etapa 7: sessão

- Data e hora: 05/12/2026, 00:42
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
curl -s -D - -o /dev/null --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/login | grep -i set-cookie

# Login guardando o cookie num arquivo; a linha começa com #HttpOnly_
curl -s -o /dev/null -c /tmp/sessao.txt --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/login
grep sessao /tmp/sessao.txt

# Token válido: a página mostra o usuário logado
curl -s -b /tmp/sessao.txt --cacert ca/raiz/raiz.crt $URL/ | grep Logado

# Token alterado: troca o usuário e mantém a assinatura
python3 falhas/falha7_token.py "$(grep sessao /tmp/sessao.txt | awk '{print $NF}')" teste2
curl -s -b "sessao=<token forjado>" --cacert ca/raiz/raiz.crt $URL/ | grep -c Logado   # 0 = rejeitado

# A chave do HMAC fica no app/.env, fora do Git
git check-ignore -v app/.env
```

No navegador, faça login e capture a tela das ferramentas de desenvolvedor (aba Armazenamento
no Firefox, Aplicação no Chrome) com o cookie `sessao` e seus atributos.

## Evidência

Saída de `./scripts/etapas.sh 7`. Os trechos abaixo vêm da saída sem edição; `[...]`
marca linhas omitidas.

```text
$ curl -s -D - -o /dev/null --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/login | grep -i set-cookie
set-cookie: sessao="eyJ1c3VhcmlvIjogInRlc3RlMSIsICJleHAiOiAxNzk2NDQ3NTc1fQ==.13610cc3650633e41cba29be0e1eea0404359e237d889bdb9d5820dd1df419bb"; HttpOnly; Max-Age=1800; Path=/; SameSite=strict; Secure

$ grep sessao $SESSAO
#HttpOnly_intranet.rh-vertice.lab	FALSE	/	TRUE	1796447576	sessao	"eyJ1c3VhcmlvIjogInRlc3RlMSIsICJleHAiOiAxNzk2NDQ3NTc2fQ==.bbfb7919b501d81696d86f0ce1066bc3d70c815b8cdb0d9bd61f8033dc589c37"

$ curl -s -b $SESSAO --cacert ca/raiz/raiz.crt $URL/ | grep Logado
      <span class="perfil-nome">Logado como teste1</span>

$ python3 falhas/falha7_token.py "$(grep sessao $SESSAO | awk "{print \$NF}")" teste2
Token original: {'usuario': 'teste1', 'exp': 1796447576}
Token forjado:  eyJ1c3VhcmlvIjogInRlc3RlMiIsICJleHAiOiAxNzk2NDQ3NTc2fQ==.bbfb7919b501d81696d86f0ce1066bc3d70c815b8cdb0d9bd61f8033dc589c37

$ curl -s -b "sessao=$FORJADO" --cacert ca/raiz/raiz.crt $URL/ | grep -c Logado
0

$ git check-ignore -v app/.env
.gitignore:4:.env	app/.env
```

A captura das ferramentas de desenvolvedor do navegador ainda precisa ser feita.

Verificação automática do `etapas.sh`:

```text
== Verificação da etapa 7 ==
  [ok]     cookie com Secure, HttpOnly, SameSite e expiração
  [ok]     token válido aceito
  [ok]     token alterado rejeitado
  [ok]     chave do HMAC fora do Git

Etapa 7 concluída: a verificação passou.
```

## Conclusão

A hipótese se confirmou. O `Set-Cookie` saiu com `HttpOnly`, `Max-Age=1800`, `SameSite=strict` e
`Secure`, e o arquivo de cookies marcou a linha com `#HttpOnly_`. O token válido abriu a página
como `teste1`.

No token forjado, o corpo mudou de `teste1` para `teste2` e a assinatura ficou igual à original
(`bbfb7919...9c37`). A app recalculou o HMAC do corpo novo, o resultado não bateu com a assinatura
e o `grep -c Logado` deu 0: a requisição foi tratada como deslogada. A chave do HMAC fica no
`app/.env`, que o `.gitignore` bloqueia.


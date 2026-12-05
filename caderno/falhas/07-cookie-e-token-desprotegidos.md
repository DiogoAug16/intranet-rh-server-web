# Falha 7: cookie e token desprotegidos

- Data e hora:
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

Rode a partir da raiz do repositório.

```bash
git switch -c falha-7
```

Edite três pontos:

1. Em `app/rotas/contas.py`, tire `secure=True, httponly=True` do `set_cookie`.
2. Em `app/seguranca/sessao.py`, troque `return f"{corpo}.{assinar(corpo)}"` por `return f"{corpo}."` (token
   sem HMAC) e, em `ler_token`, comente as duas linhas do `if not hmac.compare_digest(...)`.
3. Em `servidor/docker-compose.yml`, adicione `ports: ["8080:5000"]` no serviço `app`, para
   servir a app por HTTP.

```bash
docker compose -f servidor/docker-compose.yml up -d --build
```

Abra o Wireshark na interface loopback (`lo0` no macOS) com o filtro `tcp.port == 8080`, faça
login em `http://127.0.0.1:8080` e capture a tela com a senha e o cookie em texto claro.

```bash
URL=http://127.0.0.1:8080

# Cookie sem Secure e sem HttpOnly
curl -s -D - -o /dev/null -c /tmp/sessao.txt -d "usuario=teste1&senha=senha12345" $URL/login | grep -i set-cookie

# Token forjado aceito
python3 falhas/falha7_token.py "$(grep sessao /tmp/sessao.txt | awk '{print $NF}')" teste2
curl -s -b "sessao=<token forjado>" $URL/ | grep Logado
```

## Evidência

<!-- Capturas: salve cada imagem em caderno/falhas/img/ com o nome abaixo e troque este
comentário pelas linhas de imagem:
![descrição da captura](img/falha-07-wireshark.png)
-->

<!-- Cole a captura do Wireshark, o Set-Cookie e a página mostrando "Logado como teste2". -->

## Correção

```bash
git restore --source=main app/rotas/contas.py app/seguranca/sessao.py servidor/docker-compose.yml
docker compose -f servidor/docker-compose.yml up -d --build
```

## Reteste

```bash
URL=https://intranet.rh-vertice.lab

# Cookie com Secure e HttpOnly de novo
curl -s -D - -o /dev/null -c /tmp/sessao.txt --cacert ca/raiz/raiz.crt \
  -d "usuario=teste1&senha=senha12345" $URL/login | grep -i set-cookie

# Token forjado rejeitado (0 = não está logado)
python3 falhas/falha7_token.py "$(grep sessao /tmp/sessao.txt | awk '{print $NF}')" teste2
curl -s -b "sessao=<token forjado>" --cacert ca/raiz/raiz.crt $URL/ | grep -c Logado

# A porta HTTP da app fechou de novo (tem que falhar)
curl -s http://127.0.0.1:8080/
```

<!-- Cole a saída do reteste. -->

## Conclusão

<!-- A hipótese se confirmou? Por quê? -->

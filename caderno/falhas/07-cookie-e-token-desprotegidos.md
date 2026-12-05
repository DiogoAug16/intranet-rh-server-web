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
curl -s -D - -o /dev/null -c /tmp/sessao.txt -d "usuario=teste1&senha=senha12345" $URL/login | grep -i set-cookie

# Token forjado aceito
FORJADO=$(python3 falhas/falha7_token.py "$(grep sessao /tmp/sessao.txt | awk '{print $NF}')" teste2 | tail -1 | awk '{print $NF}')
curl -s -b "sessao=$FORJADO" $URL/ | grep Logado
```

Pare o `tshark` com Ctrl+C e mostre a senha e o cookie em texto claro:

```bash
tshark -r caderno/falhas/saidas/falha-07.pcap -Y 'http.request.method == "POST" || http.set_cookie' \
  -T fields -e http.request.uri -e urlencoded-form.value -e http.set_cookie
```

No Wireshark, abrimos o `falha-07.pcap`, filtramos por `http` e selecionamos o `POST /login`, com
o formulário e o `Set-Cookie` à vista.

## Evidência

<!-- Capturas: salve cada imagem em caderno/falhas/img/ com o nome abaixo e troque este
comentário pelas linhas de imagem:
![descrição da captura](img/falha-07-wireshark.png)
-->

<!-- Cole a captura do Wireshark, o Set-Cookie e a página mostrando "Logado como teste2". -->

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
  -d "usuario=teste1&senha=senha12345" $URL/login | grep -i set-cookie

# Token forjado rejeitado (0 = não está logado)
FORJADO=$(python3 falhas/falha7_token.py "$(grep sessao /tmp/sessao.txt | awk '{print $NF}')" teste2 | tail -1 | awk '{print $NF}')
curl -s -b "sessao=$FORJADO" --cacert ca/raiz/raiz.crt $URL/ | grep -c Logado

# A porta HTTP da app fechou de novo (tem que falhar)
curl -s http://127.0.0.1:8080/
```

<!-- Cole a saída do reteste. -->

## Conclusão

<!-- A hipótese se confirmou? Por quê? -->

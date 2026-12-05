# Parte 2: falhas controladas

Provocamos cada falha numa branch própria (`git switch -c falha-N`), a partir da versão estável
já commitada, no ciclo hipótese → execução → evidência → correção → reteste. Cada falha também
tem uma entrada em `caderno/falhas/`, com os mesmos comandos e espaço para a evidência.

| # | Falha | Como injetar | Evidência esperada |
|---|---|---|---|
| 1 | Certificado vencido ou SAN errado | Emitir com datas passadas ou com outro domínio | curl, navegador e `s_client` recusam, cada um com sua mensagem |
| 2 | Intermediária sem pathLen e keyUsage | Criar outra intermediária sem restrições | `openssl verify` aceita e `-x509_strict` recusa; navegadores divergem |
| 3 | Certificado de cliente revogado | `./ca/revogar.sh clientes/admin.crt` | `/admin` recusado; medimos o tempo até a rejeição |
| 4 | TLS antigo e suítes CBC | Liberar TLS 1.0 a 1.2 no `nginx.conf` | `testssl.sh` mostra os protocolos antigos; a correção volta ao 1.3 |
| 5 | Senhas em MD5 e SHA-256 sem sal | `falhas/falha5_dicionario.py` | Milhões de tentativas por segundo contra poucas no Argon2id |
| 6 | Nonce repetido no AES-GCM | `falhas/falha6_nonce.py` | XOR dos cifrados = XOR dos textos; a segunda mensagem sai sem a chave |
| 7 | Cookie e token desprotegidos | Tirar `Secure`/`HttpOnly`, servir por HTTP, token sem HMAC | Cookie visível no Wireshark; token forjado aceito sem HMAC |

## Roteiro

Rode os comandos de dentro de `ca/`, a não ser quando o passo indicar outra pasta.

Atalho usado nos testes:

```bash
URL=https://intranet.rh-vertice.lab
```

### 1. Certificado expirado ou SAN errado

```bash
# Vencido: mesma chave do servidor, datas no passado
openssl req -config openssl.cnf -new -key ../servidor/certs/servidor.key -subj "/CN=intranet.rh-vertice.lab" \
  -addext "subjectAltName=DNS:intranet.rh-vertice.lab,DNS:rh.vertice.lab,DNS:localhost" -out intermediaria/vencido.csr
openssl ca -config openssl.cnf -name ca_intermediaria -batch -notext -extensions ext_servidor \
  -startdate 20250101000000Z -enddate 20250201000000Z -in intermediaria/vencido.csr -out intermediaria/vencido.crt
cat intermediaria/vencido.crt intermediaria/intermediaria.crt > ../servidor/certs/cadeia.pem
docker compose -f ../servidor/docker-compose.yml exec nginx nginx -s reload
```

Para o SAN errado, repitam trocando o `subjectAltName` por `DNS:outro.rh-vertice.lab` e sem as datas.
Teste nos três clientes e anote as mensagens:

```bash
curl --cacert raiz/raiz.crt $URL
openssl s_client -connect intranet.rh-vertice.lab:443 -CAfile raiz/raiz.crt -verify_hostname intranet.rh-vertice.lab </dev/null
```

Correção: `./emitir_servidor.sh` e reload.

### 2. Intermediária sem pathLen e sem keyUsage

```bash
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:4096 -out intermediaria/fraca.key
openssl req -config openssl.cnf -new -key intermediaria/fraca.key -subj "/CN=Intermediaria Fraca" -out intermediaria/fraca.csr
openssl ca -config openssl.cnf -name ca_raiz -batch -notext -days 365 -extfile <(echo "basicConstraints=CA:TRUE") \
  -in intermediaria/fraca.csr -out intermediaria/fraca.crt
openssl x509 -req -in intermediaria/servidor.csr -CA intermediaria/fraca.crt -CAkey intermediaria/fraca.key -days 180 \
  -copy_extensions copy -extfile <(echo "extendedKeyUsage=serverAuth") -out intermediaria/servidor_fraca.crt

openssl verify -CAfile raiz/raiz.crt -untrusted intermediaria/fraca.crt intermediaria/servidor_fraca.crt
openssl verify -x509_strict -CAfile raiz/raiz.crt -untrusted intermediaria/fraca.crt intermediaria/servidor_fraca.crt
```

O primeiro `verify` aceita e o `-x509_strict` recusa. Monte a cadeia (`servidor_fraca.crt` + `fraca.crt`)
em `../servidor/certs/cadeia.pem`, recarregue o nginx e anote o que curl, Firefox e Chrome fazem.

### 3. Certificado de cliente revogado

Deixe este laço rodando num terminal:

```bash
while true; do
  echo "$(date +%T) $(curl -s -o /dev/null -w '%{http_code}' --cacert raiz/raiz.crt \
    --cert clientes/admin.crt --key clientes/admin.key $URL/admin)"
  sleep 0.2
done
```

Em outro: `./revogar.sh clientes/admin.crt`. O tempo entre "CRL publicada" e o primeiro código diferente de 200
é o tempo até a rejeição. As requisições que já estavam no meio do reload ainda podem receber 200.

Correção: emitir um certificado novo (`./emitir_cliente.sh admin`) e importar o `.p12` novo no navegador.

### 4. TLS antigo e suítes CBC

Em `servidor/nginx.conf`, na branch:

```nginx
ssl_protocols TLSv1 TLSv1.1 TLSv1.2 TLSv1.3;
ssl_ciphers ECDHE-ECDSA-AES128-SHA:ECDHE-ECDSA-AES256-SHA:@SECLEVEL=0;
```

`testssl.sh https://intranet.rh-vertice.lab` antes e depois. A correção é voltar para `ssl_protocols TLSv1.3;`.

### 5. MD5 e SHA-256 sem sal

```bash
python3 falhas/falha5_dicionario.py   # da raiz do repositório
```

### 6. Nonce reutilizado

```bash
python3 falhas/falha6_nonce.py
```

### 7. Cookie e token desprotegidos

Na branch:

1. Em `app/rotas/contas.py`, tire `secure=True, httponly=True` do `set_cookie`.
2. Em `app/seguranca/sessao.py`, no `criar_token`, troque `return f"{corpo}.{assinar(corpo)}"` por `return f"{corpo}."` (token sem HMAC)
   e, em `ler_token`, comente as duas linhas do `if not hmac.compare_digest(...)`.
3. Em `servidor/docker-compose.yml`, adicione `ports: ["8080:5000"]` no serviço `app` para servir por HTTP
   (a porta 5000 do Mac costuma estar ocupada pelo AirPlay).

Faça login em `http://127.0.0.1:8080` (pelo IP, porque o HSTS já gravado vale para `localhost`) e capture
no Wireshark, interface loopback, filtro `tcp.port == 8080`. Para o token:

```bash
python3 falhas/falha7_token.py "<valor do cookie sessao>" outro_usuario
curl -b "sessao=<token forjado>" http://127.0.0.1:8080/
```

Sem HMAC a página mostra "Logado como outro_usuario". Na versão estável, pegue um token válido pelo HTTPS,
forje com o mesmo script e confirme que a app volta para o login. A correção é desfazer os três passos.

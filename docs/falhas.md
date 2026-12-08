# Parte 2: falhas controladas

Na Parte 2, desligamos de propósito uma proteção da Parte 1 para ver o ataque acontecer,
detectá-lo e corrigi-lo. Cada falha segue o ciclo hipótese → execução → evidência → correção →
reteste, e os comandos exatos ficam na entrada da falha em [`caderno/falhas/`](../caderno/falhas/).

| # | Falha | Como injetar | Evidência esperada |
|---|---|---|---|
| 1 | Certificado vencido ou SAN errado | Emitir com datas passadas ou com outro domínio | curl, navegador e `s_client` recusam, cada um com sua mensagem |
| 2 | Intermediária sem pathLen e keyUsage | Criar outra intermediária sem restrições | `openssl verify`, curl e navegador aceitam; `-x509_strict` recusa |
| 3 | Certificado de cliente revogado | `./ca/revogar.sh clientes/admin.crt` | `/admin` recusado; medimos o tempo até a rejeição |
| 4 | TLS antigo e suítes CBC | Liberar TLS 1.0 a 1.2 no `nginx.conf` | `testssl.sh` mostra os protocolos antigos; a correção volta ao 1.3 |
| 5 | Senhas em MD5 e SHA-256 sem sal | `./scripts/falhas/05-md5-e-sha256-sem-sal.sh` | Milhões de tentativas por segundo contra poucas no Argon2id |
| 6 | Nonce repetido no AES-GCM | `./scripts/falhas/06-nonce-reutilizado.sh` | XOR dos cifrados = XOR dos textos; a segunda mensagem sai sem a chave |
| 7 | Cookie e token desprotegidos | Tirar `Secure`/`HttpOnly`, servir por HTTP, token sem HMAC | Cookie visível no Wireshark; token forjado aceito sem HMAC |

## Antes de começar

- Termine as oito etapas da Parte 1: as falhas partem da versão estável da `main`.
- As falhas 1, 2, 3, 4 e 7 mexem no servidor, então cada uma roda numa branch própria:
  `git switch -c falha-N` no começo e `git switch main` depois do reteste.
- Os certificados ficam fora do Git. Nas falhas 1, 2 e 3, trocar de branch não desfaz a injeção;
  quem desfaz é o passo de correção da entrada.
- Os comandos das falhas 1, 2 e 3 rodam de dentro de `ca/` e pedem as senhas da CA.
- O script de cada falha, em `scripts/falhas/`, roda a falha inteira, da injeção ao reteste, com os mesmos comandos
  da entrada ([`scripts.md`](scripts.md#falhas)).

## 1. Certificado vencido ou SAN errado

O cliente confere duas coisas no certificado do servidor: se a data atual está dentro da validade
e se algum SAN é igual ao nome acessado. Um cliente que aceitasse um certificado vencido ou de
outro nome aceitaria também um servidor falso com um certificado roubado ou emitido para outro
site. Validade e nome são dois critérios da lista que o cliente confere
([`funcionamento.md`](funcionamento.md#o-que-o-cliente-confere)), e cada caso quebra um deles. A
assinatura da intermediária continua válida nos dois, então a cadeia sozinha não basta.

- **Injeção:** emitir um certificado com datas no passado (`-startdate` e `-enddate` no
  `openssl ca`) e outro com o SAN `outro.rh-vertice.lab`, montar a cadeia com cada um e recarregar
  o nginx.
- **O que observar:** a mensagem de curl, `s_client` e navegador em cada caso. O curl e o
  `s_client` dizem `certificate has expired` ou acusam o nome que não confere; o navegador mostra
  uma página de erro diferente para cada caso.
- **Correção:** voltar o `cadeia.pem` para o certificado da etapa 3 (`ca/intermediaria/servidor.crt`)
  e recarregar o nginx.
- **Comandos:** [`caderno/falhas/01-certificado-vencido-ou-san-errado.md`](../caderno/falhas/01-certificado-vencido-ou-san-errado.md)

## 2. Intermediária sem pathLen e sem keyUsage

O `pathlen:0` impede a intermediária de criar outras CAs, e o `keyUsage` limita a chave a assinar
certificados e CRLs. Sem os dois, uma intermediária vazada poderia criar sub-CAs e emitir
certificados para qualquer site, e nada na cadeia limitaria isso. A falha tira da intermediária
dois critérios da validação: a restrição (`pathlen`) e a finalidade (`keyUsage`).

- **Injeção:** criar uma intermediária só com `CA:TRUE`, emitir por ela o certificado do servidor
  e colocar essa cadeia no nginx.
- **O que observar:** clientes diferentes validam de formas diferentes. O `openssl verify` comum
  aceita a cadeia, e o curl e o navegador também; o `-x509_strict` recusa por falta de keyUsage.
- **Correção:** voltar o `cadeia.pem` para o certificado da etapa 3 e a intermediária correta, e
  recarregar o nginx.
- **Comandos:** [`caderno/falhas/02-intermediaria-sem-restricoes.md`](../caderno/falhas/02-intermediaria-sem-restricoes.md)

## 3. Certificado de cliente revogado

A revogação invalida um certificado antes do vencimento, por exemplo o de um administrador
desligado, ou de alguém que perdeu a chave. Quem tem a chave roubada ainda produz assinaturas
válidas na matemática, então só a CRL avisa o servidor para recusar o certificado. O nginx só
aplica a revogação quando lê a CRL nova, no reload.

- **Injeção:** `./ca/revogar.sh clientes/admin.crt`, com um laço de `curl` no `/admin` rodando em
  outro terminal.
- **O que observar:** o `/admin` passa de 200 para 400, e o tempo entre a revogação e a primeira
  rejeição. Requisições feitas durante o reload ainda podem receber 200, porque os workers antigos
  do nginx usam a CRL anterior até terminar.
- **Correção:** emitir um certificado novo para o admin e trocar o certificado no navegador
  ([como](instalacao_e_uso.md#trocar-o-certificado-do-admin-depois-da-falha-3)).
- **Comandos:** [`caderno/falhas/03-certificado-de-cliente-revogado.md`](../caderno/falhas/03-certificado-de-cliente-revogado.md)

## 4. Versões antigas de TLS e suítes CBC

O TLS 1.0 e o 1.1 estão obsoletos, e as suítes CBC já foram alvo de ataques de
padding oracle, como o Lucky Thirteen. A ficha permite só TLS 1.3, que não tem suítes CBC.

- **Injeção:** liberar `TLSv1 TLSv1.1 TLSv1.2` no `nginx.conf` com suítes `ECDHE-ECDSA-AES*-SHA`
  e `@SECLEVEL=0`. Sem esse nível de segurança, o OpenSSL 3 recusa o TLS 1.0 mesmo liberado.
- **O que observar:** o `testssl.sh` antes e depois da injeção, e o `s_client -tls1_2` conectando.
- **Correção:** `git restore --source=main servidor/nginx.conf` e recriar o contêiner do nginx
  (`docker compose up -d --force-recreate nginx`), que monta o arquivo antigo até ser recriado.
- **Comandos:** [`caderno/falhas/04-tls-antigo-e-suites-cbc.md`](../caderno/falhas/04-tls-antigo-e-suites-cbc.md)

## 5. Senhas em MD5 e SHA-256 sem sal

MD5 e SHA-256 são rápidos de propósito, e sem sal a mesma senha sempre gera o mesmo hash. Quem
copia o banco testa milhões de senhas por segundo e compara cada hash calculado com todos os
usuários de uma vez. O Argon2id gasta ~500 ms por tentativa, e o salt obriga a repetir o ataque
para cada usuário.

- **Execução:** `./scripts/falhas/05-md5-e-sha256-sem-sal.sh`. O script monta uma base sintética de 10 usuários e um
  dicionário de 20 mil senhas e mede as tentativas por segundo em cada esquema.
- **O que observar:** a diferença de ordem de grandeza entre MD5 e SHA-256 (milhões por segundo)
  e o Argon2id (cerca de 2 por segundo).
- **Correção:** a app já guarda as senhas com Argon2id e salt aleatório (`app/seguranca/senhas.py`).
- **Comandos:** [`caderno/falhas/05-md5-e-sha256-sem-sal.md`](../caderno/falhas/05-md5-e-sha256-sem-sal.md)

## 6. Nonce reutilizado no AEAD

O AES-GCM cifra com o XOR de um fluxo de chave que depende só da chave e do nonce
([`funcionamento.md`](funcionamento.md#etapa-8-dados-em-repouso)). Com o mesmo nonce, o fluxo se
repete e se cancela: `c1 XOR c2 = m1 XOR m2`. Quem conhece uma das mensagens recupera a outra sem
a chave. Repetir o nonce no GCM também expõe a chave de autenticação, o que permite forjar tags.

- **Execução:** `./scripts/falhas/06-nonce-reutilizado.sh`. O script fixa o nonce em zeros e cifra dois textos
  conhecidos com a mesma chave.
- **O que observar:** os dois XOR iguais e a segunda mensagem recuperada sem a chave; com nonce
  novo, a igualdade some.
- **Correção:** a app sorteia um nonce novo a cada cifragem (`app/seguranca/cifragem.py`).
- **Comandos:** [`caderno/falhas/06-nonce-reutilizado.md`](../caderno/falhas/06-nonce-reutilizado.md)

## 7. Cookie e token desprotegidos

Sem `Secure`, o navegador manda o cookie por HTTP, e qualquer um na rede o lê. Sem `HttpOnly`, um
script injetado na página consegue ler o cookie. Sem HMAC, qualquer um altera o token e vira
outro usuário.

- **Injeção:** tirar `secure=True, httponly=True` do `set_cookie` em `app/rotas/contas.py`, emitir
  o token sem HMAC em `app/seguranca/sessao.py` e servir a app por HTTP na porta 8080, só em
  `127.0.0.1`. Enquanto essa porta estiver aberta, a app fica acessível sem passar pelo nginx, e
  um `curl -H "X-Cliente-DN: x"` entra no `/admin` sem certificado. Feche com a correção logo
  depois do teste.
- **O que observar:** a senha e o cookie em texto claro no Wireshark, e o token forjado aceito
  ("Logado como teste2").
- **Correção:** `git restore --source=main` dos três arquivos e reconstruir a app. No reteste, o
  mesmo token forjado volta para a tela de login.
- **Comandos:** [`caderno/falhas/07-cookie-e-token-desprotegidos.md`](../caderno/falhas/07-cookie-e-token-desprotegidos.md)

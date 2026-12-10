# Scripts

Os scripts de `scripts/` rodam os comandos do laboratório, conferem os resultados e gravam a
saída no caderno. Rode todos a partir da raiz do repositório.

| Script | Para que serve |
|---|---|
| `scripts/etapas/0N-*.sh` | Um script por etapa da Parte 1, com o mesmo nome da entrada do caderno: roda a etapa, confere a verificação e grava a saída |
| `scripts/etapas/todas.sh` | Roda em sequência as etapas que ainda não passaram |
| `scripts/falhas/0N-*.sh` | Um script por falha da Parte 2, com o mesmo nome da entrada do caderno: roda a falha inteira, da injeção ao reteste, e grava a saída |
| `scripts/falhas/todas.sh` | Roda as sete falhas em sequência |
| `scripts/alterar_byte.sh` | Inverte um bit de um arquivo enviado, para testar à mão a etapa 8 |
| `scripts/argon2_memoria.sh` | Muda a memória do Argon2id, prevê e mede o efeito no login |
| `scripts/importar_raiz.sh` | Troca a raiz da CA no chaveiro do sistema do macOS pela atual |
| `scripts/importar_admin.sh` | Troca o `admin` do chaveiro do macOS pelo certificado atual |
| `scripts/limpar.sh` | Volta o laboratório ao estado inicial |
| `scripts/comum.sh`, `scripts/etapas/comum.sh` e `scripts/falhas/comum.sh` | Funções usadas pelos outros scripts; não rodam sozinhos |

## Etapas

```bash
./scripts/etapas/01-ambiente-e-ficha.sh
./scripts/etapas/02-ca.sh
./scripts/etapas/03-certificados.sh
./scripts/etapas/04-crl.sh
./scripts/etapas/05-servidor-web.sh
./scripts/etapas/06-login-argon2id.sh
./scripts/etapas/07-sessao.sh
./scripts/etapas/08-dados-em-repouso.sh
./scripts/etapas/todas.sh   # as que ainda não passaram, na ordem
```

Cada script tem duas funções: `etapa`, com os comandos da etapa, e `verificar`, com os itens da
verificação do enunciado. O que é igual para todas (rodar, conferir e gravar a saída) fica em
`scripts/etapas/comum.sh`.

O `todas.sh` pula as etapas já concluídas, roda as outras na ordem e para na primeira
que falhar. Cada etapa grava a própria saída, como se fosse rodada sozinha.

Cada script segue a regra do enunciado: as etapas rodam na ordem, e cada uma só termina quando a
verificação passa. Ele faz três coisas em cada execução:

1. Confere se a etapa anterior já passou. Se não passou, ele para e diz qual etapa rodar antes.
2. Roda os comandos da etapa e mostra cada um com `$` na frente, seguido da saída.
3. Confere a verificação item a item e mostra `[ok]` ou `[falhou]`. Se todos passarem, marca a
   etapa como concluída em `caderno/etapas/saidas/.etapa-N.ok`; se algum falhar, apaga essa
   marcação e termina com erro.

A saída completa vai para `caderno/etapas/saidas/etapa-0N-AAAAMMDD-HHMMSS.txt`. As marcações
ficam fora do Git, porque cada integrante precisa rodar as etapas na própria máquina.

### O que a verificação de cada etapa confere

| Etapa | Itens conferidos |
|---|---|
| 1 | README com a tabela da Ficha 05 · nenhuma chave, `.p12` ou `.env` versionado · nenhum deles pendente no `git status` |
| 2 | Raiz com `CA:TRUE`, `keyCertSign` e `cRLSign` · intermediária com os mesmos e `pathlen:0` · as duas em RSA 4096 · raiz com 4383 dias e intermediária com 2191 · chaves cifradas com senha · `openssl verify` valida a intermediária · chave da raiz fora de `servidor/` |
| 3 | SANs do servidor iguais aos da ficha · servidor e admin em ECDSA P-256 · servidor com `serverAuth` e admin com `clientAuth` · servidor com 180 dias e admin com 60 · `openssl verify` aceita os dois · `cadeia.pem` com servidor e intermediária · `admin.p12` não abre sem senha |
| 4 | A CRL lista o certificado descartável · `openssl verify -crl_check` recusa o descartável · a CRL vale 7 dias · os certificados apontam a CRL no CRL Distribution Points |
| 5 | `s_client` negocia TLS 1.3 · TLS 1.2 recusado · curva secp384r1 e suíte ChaCha20 recusadas · `testssl.sh` mostra só TLS 1.3, só as duas suítes AES-GCM e só as curvas X25519 e P-256 · HSTS ativo · CRL publicada por HTTP · `/admin` com 403 sem certificado, aberto com o do admin e 400 com o descartável revogado (o nginx consulta a CRL) · chaves em volume somente leitura |
| 6 | Login entre 0,35 e 0,65 s (mediana de 3 logins) · a mesma senha gera hashes diferentes · o hash guarda o salt e os parâmetros |
| 7 | Cookie com `Secure`, `HttpOnly`, `SameSite` e expiração · token válido aceito · token alterado rejeitado · chave do HMAC fora do Git |
| 8 | Conteúdo em disco ilegível · download do arquivo íntegro devolve o original · um byte alterado faz o download falhar · chave mestra fora do Git |

Na etapa 6, a verificação cadastra dois usuários novos com a mesma senha, `verifica_a_HHMMSS` e
`verifica_b_HHMMSS`, para medir o login com os parâmetros atuais do `senhas.py`. A etapa não roda
o `app/medir_argon2.py`, que leva alguns minutos; ele fica à parte, para quando for preciso escolher
os parâmetros (veja [`instalacao_e_uso.md`](instalacao_e_uso.md#2-parte-1-rode-as-oito-etapas-na-ordem)).
Os dois usuários da verificação aparecem depois na lista do `/admin`. Na etapa 8, ela envia um arquivo `verifica.txt` próprio, para não
depender do contracheque que os comandos da etapa já alteraram.

### O que cada etapa pede

Antes de começar, o script pede uma vez, com confirmação e dizendo de qual chave é cada uma, as
senhas que a etapa usa. O `todas.sh` pede no começo as de todas as etapas pendentes. Depois passa
cada senha ao OpenSSL pelas variáveis `SENHA_RAIZ`, `SENHA_INTERMEDIARIA` e `SENHA_P12` (opções
`-passin env:` e `-passout env:`); se elas já estiverem no ambiente, não pergunta.

| Etapa | Pedido |
|---|---|
| 2 | Senha nova da raiz e senha nova da intermediária |
| 3 | Senha da intermediária e uma senha nova para o `admin.p12` |
| 4 | Senha da intermediária e uma senha para o `.p12` do descartável |
| 5 | Senha do `sudo`, só se o `/etc/hosts` ainda não tiver os nomes da ficha |

A etapa 5 também cria o `app/.env` com chaves novas, se ele não existir ou estiver com chaves
vazias, e usa a imagem Docker do `testssl.sh` quando ele não está instalado.

## Falhas

```bash
./scripts/falhas/01-certificado-vencido-ou-san-errado.sh   # certificado vencido e SAN errado
./scripts/falhas/02-intermediaria-sem-restricoes.sh        # intermediária sem pathlen e sem keyUsage
./scripts/falhas/03-certificado-de-cliente-revogado.sh     # admin revogado durante um laço no /admin
./scripts/falhas/04-tls-antigo-e-suites-cbc.sh             # TLS 1.0 a 1.2 e suítes CBC no nginx.conf
./scripts/falhas/05-md5-e-sha256-sem-sal.sh                # ataque de dicionário: MD5 x SHA-256 x Argon2id
./scripts/falhas/06-nonce-reutilizado.sh                   # nonce repetido no AES-GCM
./scripts/falhas/07-cookie-e-token-desprotegidos.sh        # cookie sem Secure e HttpOnly, token sem HMAC e app por HTTP
./scripts/falhas/todas.sh                                  # as sete, na ordem
```

As falhas 1, 2 e 7 param antes da correção, esperando um Enter, e dizem o que abrir no navegador
para mostrar a falha no ar. O aviso da pausa aparece só no terminal, fora da saída gravada. Um
Ctrl+C na pausa também desfaz a injeção.

Cada script tem a função `falha`, com a injeção, a evidência, a correção e o reteste. O que é
igual para todas (senhas, `nginx` e gravar a saída) fica em `scripts/falhas/comum.sh`. O `todas.sh`
pede no começo as senhas da CA e para se alguma falha não conseguir começar. Ele roda as sete na
branch atual, sem o `git switch -c falha-N` de cada uma; como cada falha desfaz a própria injeção
no fim, o repositório volta ao estado de antes.

Cada script roda os mesmos comandos das entradas em [`caderno/falhas/`](../caderno/falhas/), na
ordem injeção, evidência, correção e reteste, e grava tudo em
`caderno/falhas/saidas/falha-0N-AAAAMMDD-HHMMSS.txt`.

| Falha | O que o script faz além dos comandos da entrada |
|---|---|
| 1, 2 e 3 | Pede as senhas da CA sem mostrar na tela e confere cada uma abrindo a chave antes de começar. Também lê `SENHA_RAIZ`, `SENHA_INTERMEDIARIA` e `SENHA_P12` do ambiente |
| 3 | Roda o laço no `/admin` em segundo plano, revoga o certificado e mostra o tempo até a primeira recusa. No fim, o admin tem um certificado novo, que precisa ser importado no navegador ([como](instalacao_e_uso.md#trocar-o-certificado-do-admin-depois-da-falha-3)) |
| 4 e 7 | Recusa começar se o `nginx.conf` (falha 4) ou os arquivos da app e o `compose.yaml` (falha 7) tiverem alterações não salvas, porque a correção os restaura com `git restore` |
| 7 | Grava a porta 8080 com o `tshark`, se ele estiver instalado, num `.pcap` com o mesmo nome da saída |

Nas falhas 1, 2, 4 e 7, um Ctrl+C no meio também desfaz a injeção. Na falha 7, isso fecha a porta
8080, que deixa a app acessível sem passar pelo nginx. O que depende do navegador (falhas 1, 2 e 3)
e do Wireshark (falha 7) fica fora do script; a entrada de cada falha diz o que conferir.

## alterar_byte.sh

```bash
./scripts/alterar_byte.sh teste1 relatorio.pdf              # inverte um bit do último byte (tag)
./scripts/alterar_byte.sh teste1 relatorio.pdf 80           # ou de outra posição, a partir de 0
./scripts/alterar_byte.sh teste1 relatorio.pdf --desfazer   # volta o arquivo original
```

Faz à mão o que a etapa 8 testa: altera um bit do `.bin` no disco, como faria quem tem acesso ao
servidor. O arquivo é o nome que aparece na página. O script diz em qual parte do `.bin` o byte
caiu (nonce da DEK, DEK cifrada, nonce do arquivo, conteúdo cifrado ou tag) e guarda o original em
`<arquivo>.bin.original`, que a página não lista. Em qualquer parte, o download passa a falhar com
erro 500; depois do `--desfazer`, volta a funcionar.

O `contracheque.txt` do `teste1` já sai alterado da etapa 8, então o download dele falha desde o
começo. Para o teste, envie um arquivo novo pela página.

## argon2_memoria.sh

```bash
./scripts/argon2_memoria.sh 256           # 256 MiB, medindo o login do teste1
./scripts/argon2_memoria.sh 1024 teste2   # 1 GiB, com outro usuário
```

Para mostrar o efeito da memória do Argon2id. Pede a senha do usuário (ou lê `SENHA` do ambiente),
mede 3 logins com os parâmetros atuais e mostra a previsão: o tempo é proporcional à memória, e o
1º login depois da troca soma dois hashes, porque confere a senha com a memória gravada no hash
salvo e regrava o hash com a nova. Depois de um Enter, troca o `memory_cost` no
`app/seguranca/senhas.py`, reconstrói a app e mede de novo. No fim, ou no Ctrl+C, restaura o arquivo
do último commit, reconstrói a app e faz um login para o hash do usuário voltar aos parâmetros
originais. Aceita de 8 a 1024 MiB, o limite da ficha.

## importar_raiz.sh

```bash
./scripts/importar_raiz.sh
```

Só no macOS. Depois de recriar a CA (`limpar.sh` e a etapa 2 de novo), a raiz muda de chave e o
navegador recusa o site com `NET::ERR_CERT_AUTHORITY_INVALID`. O script tira do chaveiro do sistema
toda `RH Vertice Raiz` com impressão digital diferente da `ca/raiz/raiz.crt`, instala a atual como
raiz confiável, se faltar, e confere que o macOS confia nela. Pede a senha do macOS para o `sudo`.
Depois, feche o navegador (Cmd+Q). Para o `/admin`, rode também o `importar_admin.sh`.

## importar_admin.sh

```bash
./scripts/importar_admin.sh
```

Só no macOS. Tira do chaveiro de login todo `admin` anterior (o revogado da falha 3 ou o de uma CA
antiga), gera uma cópia do `ca/clientes/admin.p12` no formato que o Acesso às Chaves abre, com uma
senha sorteada que ninguém precisa digitar, importa a cópia liberando o Edge e a apaga. No fim,
confere que o `admin` do chaveiro é o do arquivo. Depois, feche o navegador (Cmd+Q) e abra o
`/admin`.

## limpar.sh

```bash
./scripts/limpar.sh            # mantém as saídas já gravadas
./scripts/limpar.sh --saidas   # apaga também as saídas
```

Derruba os contêineres e apaga a CA, os certificados, os dados da app, o `app/.env` e as
marcações das etapas. Antes de apagar, lista tudo e só continua se você digitar `limpar`. Código,
caderno, documentação e os scripts de `ca/` ficam como estão.

## O que os scripts gravam e o que deixam de fora

Cada saída começa com o nome da entrada, a data e a hora. Os scripts não gravam senhas: os scripts leem
as senhas sem mostrar na tela, antes de abrir a saída, e passa ao OpenSSL só o nome da variável. As chaves do `app/.env` também não aparecem,
nem quando a etapa 5 cria o arquivo. A senha do usuário de teste sai como `********`: os scripts
passam a saída por um filtro (`mascarar`, no `comum.sh`) antes de mostrar e gravar.
O token de sessão da etapa 7 aparece na saída; ele expira
em 30 minutos e vale só para o laboratório.

# Instalação e uso

## Pré-requisitos

O laboratório roda em Linux, macOS e Windows. Os scripts são Bash: no Linux e no macOS, rode-os
no terminal; no Windows, rode-os no WSL 2, com a integração do WSL ligada no Docker Desktop.

- OpenSSL 3 ou mais novo. Confira com `openssl version`; se aparecer LibreSSL ou OpenSSL 1.x,
  instale a versão nova pelo gerenciador de pacotes do sistema.
- Docker com Docker Compose.
- Python 3.11 ou mais novo, para os scripts das falhas e os testes (as versões fixas do
  `requirements.txt` não instalam em versões anteriores).
- `testssl.sh`, para a falha 4. Sem ele instalado, use a imagem Docker, como a etapa 5 já faz:
  `docker run --rm --add-host intranet.rh-vertice.lab:host-gateway drwetter/testssl.sh:3.2`
  seguido das opções e da URL.
- Wireshark, para a falha 7.

## Passo a passo completo

Rode todos os comandos a partir da raiz do repositório. Os scripts de `scripts/` executam os
comandos de cada etapa, conferem a verificação e gravam a saída no caderno. Não rode à parte os
scripts de `ca/` (`criar_ca.sh`, `emitir_servidor.sh` e os outros): os scripts das etapas já chamam cada um
na etapa certa, e rodar de novo gera chaves que não batem com os certificados emitidos.

### 1. Prepare a máquina

```bash
# Nomes da ficha apontando para a máquina local (só na primeira vez)
echo "127.0.0.1 intranet.rh-vertice.lab rh.vertice.lab" | sudo tee -a /etc/hosts

# Ambiente Python dos scripts e dos testes
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt

# Testes da sessão e da cifragem; não precisam do laboratório no ar
pytest
```

No Windows, o navegador lê o arquivo de hosts do próprio Windows. Abra
`C:\Windows\System32\drivers\etc\hosts` como administrador e acrescente a mesma linha
`127.0.0.1 intranet.rh-vertice.lab rh.vertice.lab`.

Se o laboratório já rodou antes nesta máquina, comece do zero com `./scripts/limpar.sh` (veja
[Recomeçar do zero](#recomeçar-do-zero)).

### 2. Parte 1: rode as oito etapas, na ordem

```bash
./scripts/etapas/todas.sh                 # as oito em sequência
./scripts/etapas/01-ambiente-e-ficha.sh   # ou uma de cada vez, de 01 a 08 (veja scripts/etapas/)
```

Cada etapa termina com a verificação do enunciado, item a item, marcado `[ok]` ou `[falhou]`. A
etapa só conta como concluída quando todos os itens passam, e o script recusa a etapa seguinte
enquanto isso não acontece.

O `todas.sh` roda as etapas que ainda não passaram e para na primeira que falhar. Corrija
a causa e rode `./scripts/etapas/todas.sh` de novo: ele pula as concluídas e continua dali.

Antes de começar, o script pede uma vez, sem mostrar na tela e dizendo de qual chave é cada uma,
as senhas que a etapa usa: a da CA raiz, a da CA intermediária e a dos arquivos `.p12`, cada uma
com confirmação. O `todas.sh` pede no começo as de todas as etapas pendentes. Use uma
senha diferente para cada uma; se a raiz e a intermediária tiverem a mesma senha, quem descobrir
uma abre as duas chaves. As senhas ficam só na memória do script e não vão para arquivo nem para
o caderno.

| Etapa | O que o script faz | O que ele pede | O que fazer depois |
|---|---|---|---|
| 1 | Confere o `.gitignore` e o README | Nada | Nada |
| 2 | Cria a CA raiz e a intermediária | Uma senha nova para a raiz e outra para a intermediária | Guarde as duas senhas fora do repositório |
| 3 | Emite o certificado do servidor e o `admin.p12` | A senha da intermediária e uma senha nova para o `.p12` | Nada |
| 4 | Emite e revoga um certificado descartável | A senha da intermediária e uma senha para o `.p12` do descartável | Nada |
| 5 | Cria o `app/.env` se faltar, sobe o nginx e a app e testa o TLS com `testssl.sh` | A senha do `sudo`, só se o `/etc/hosts` ainda não tiver os nomes | Instale `ca/raiz/raiz.crt` e importe `ca/clientes/admin.p12` no navegador (veja [Como usar](#como-usar)) |
| 6 | Reconstrói a app e mede o login com os parâmetros do `app/seguranca/senhas.py` | Nada | Nada |
| 7 | Confere o cookie e um token alterado | Nada | Nada |
| 8 | Envia um arquivo cifrado e altera um byte no disco | Nada | Nada |

Os parâmetros do Argon2id no `senhas.py` foram medidos numa máquina específica. Numa máquina
diferente, depois da etapa 5, meça de novo, coloque em `PasswordHasher(...)` os valores que a
medição indicar e rode a etapa 6 outra vez. A medição leva alguns minutos e não faz parte do
script da etapa:

```bash
docker compose run --rm app python medir_argon2.py
./scripts/etapas/06-login-argon2id.sh
```

Sem o `testssl.sh` instalado, a etapa 5 usa a imagem Docker dele. A intranet fica no ar em
`https://intranet.rh-vertice.lab` a partir da etapa 5.

### 3. Parte 2: provoque as sete falhas

A Parte 2 parte da versão estável da `main`. Cada falha roda inteira por script, da injeção ao
reteste:

```bash
./scripts/falhas/01-certificado-vencido-ou-san-errado.sh   # uma de cada vez, de 01 a 07 (veja scripts/falhas/)
```

As falhas 5 e 6 não mexem no servidor. As falhas 1, 2, 3, 4 e 7 mexem em certificados, no
`nginx.conf` ou no código, então cada uma roda numa branch própria. Para cada uma:

1. Crie a branch: `git switch -c falha-N`.
2. Rode `./scripts/falhas/0N-*.sh`, ou siga os comandos da entrada `caderno/falhas/0N-*.md` um a um.
3. Volte para a `main`: `git switch main`.

Termine cada falha com a correção e o reteste antes de começar a próxima. Os certificados ficam
fora do Git, então nas falhas 1, 2 e 3 quem desfaz a injeção é o passo de correção da entrada
(voltar ao certificado da etapa 3 nas falhas 1 e 2, emitir um novo na falha 3), e não a troca de
branch.

### 4. Pare o laboratório

```bash
docker compose down
```

Para subir de novo sem refazer nada, rode `docker compose up -d`.

## Recomeçar do zero

O `scripts/limpar.sh` volta o laboratório ao estado inicial. Ele derruba os contêineres e apaga a
CA, os certificados, os dados da app, o `app/.env` e as marcações das etapas concluídas. Código,
caderno e documentação ficam como estão. Antes de apagar, o script pede que você digite `limpar`.

```bash
./scripts/limpar.sh            # mantém as saídas já gravadas em caderno/*/saidas/
./scripts/limpar.sh --saidas   # apaga também essas saídas
```

Depois, comece de novo com `./scripts/etapas/todas.sh`. A CA apagada não tem como ser recuperada, e
qualquer certificado importado no navegador deixa de valer.

## Como usar

1. Instale `ca/raiz/raiz.crt` como autoridade confiável, sem desativar nenhuma verificação. A
   maioria dos navegadores usa o repositório do sistema: Autoridades de Certificação Raiz
   Confiáveis no Windows (`certmgr.msc`), Acesso às Chaves no macOS e o gerenciador de
   certificados no Linux. Navegadores com repositório próprio têm a mesma opção nas
   configurações de privacidade e segurança, em Certificados → Autoridades → Importar. Pelo
   terminal, use os comandos de [Instalar a raiz pelo terminal](#instalar-a-raiz-pelo-terminal).
2. Abra `https://intranet.rh-vertice.lab`, crie um usuário e faça login.
3. Envie um arquivo. A app guarda o arquivo cifrado em `app/dados/arquivos/<usuário>/`, e ele
   só volta legível pelo link de download.
4. Para entrar na área administrativa, importe `ca/clientes/admin.p12` no navegador, digite a
   senha do `.p12` e abra `https://intranet.rh-vertice.lab/admin`. No macOS, importe a cópia
   descrita abaixo.

### Instalar a raiz pelo terminal

Toda vez que a CA é recriada (`limpar.sh` e a etapa 2 de novo), a raiz muda de chave, mesmo com o
mesmo nome, `RH Vertice Raiz`. O navegador que ainda tem a antiga recusa o site com
`NET::ERR_CERT_AUTHORITY_INVALID`. Os comandos abaixo tiram a raiz antiga e instalam a atual.
Rode a partir da raiz do repositório e, depois, feche e abra o navegador. No macOS,
`./scripts/importar_raiz.sh` faz a troca de uma vez e confere o resultado.

```bash
# macOS: chaveiro do sistema (pede a senha do macOS)
for hash in $(security find-certificate -a -Z -c "RH Vertice Raiz" /Library/Keychains/System.keychain | awk '/SHA-256/ {print $NF}'); do
  sudo security delete-certificate -Z "$hash" /Library/Keychains/System.keychain
done
sudo security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain ca/raiz/raiz.crt

# Linux (Debian, Ubuntu e WSL): o arquivo com o mesmo nome substitui a raiz antiga
sudo cp ca/raiz/raiz.crt /usr/local/share/ca-certificates/rh-vertice-raiz.crt
sudo update-ca-certificates --fresh
```

No Windows, num PowerShell aberto como administrador:

```powershell
certutil -delstore Root "RH Vertice Raiz"
certutil -addstore -f Root ca\raiz\raiz.crt
```

O Firefox, e o Chrome no Linux, usam um repositório próprio: importe o `ca/raiz/raiz.crt` nas
configurações (Certificados → Autoridades → Importar) e apague antes a `RH Vertice Raiz` antiga.

Para conferir se a raiz instalada é a atual, compare a impressão digital do arquivo com a do
certificado que o navegador mostra no cadeado:

```bash
openssl x509 -in ca/raiz/raiz.crt -noout -fingerprint -sha256
```

### Importar o certificado do admin no macOS

`./scripts/importar_admin.sh` faz os passos abaixo de uma vez: tira do chaveiro todo `admin`
anterior, gera a cópia com uma senha sorteada, importa e confere. Os comandos à mão:

O Acesso às Chaves não abre o formato que o OpenSSL 3 usa por padrão no `.p12` (PBES2 com
AES-256 e MAC SHA-256) e recusa o arquivo dizendo que a senha está errada. Gere uma cópia no
formato antigo só para importar e importe essa cópia. Os comandos partem da raiz do repositório:

```bash
# Cópia no formato antigo (o openssl pede uma senha para ela, duas vezes)
cd ca
openssl pkcs12 -export -inkey clientes/admin.key -in clientes/admin.crt \
  -certfile intermediaria/intermediaria.crt -name admin \
  -certpbe PBE-SHA1-3DES -keypbe PBE-SHA1-3DES -macalg sha1 -out clientes/admin-macos.p12
cd ..

# Importa no chaveiro (pede a senha da cópia)
security import ca/clientes/admin-macos.p12 -k ~/Library/Keychains/login.keychain-db \
  -T "/Applications/Microsoft Edge.app"
```

O `-T` libera o navegador para usar a chave sem perguntar; troque o caminho se usar outro.

### Trocar o certificado do admin depois da falha 3

A falha 3 revoga o certificado do admin e emite outro, com chave nova. O navegador continua com o
revogado, e o `/admin` responde 400. Tire o revogado do chaveiro antes de importar o novo; sem
isso, o navegador oferece os dois. No macOS, `./scripts/importar_admin.sh` faz a troca inteira; à mão:

```bash
security delete-identity -c admin ~/Library/Keychains/login.keychain-db
```

Depois gere e importe a cópia como na seção anterior, feche o navegador por completo (Cmd+Q),
porque ele guarda o certificado escolhido até fechar, abra `/admin` e escolha `admin`. Para
conferir pelo terminal, `security find-identity -v ~/Library/Keychains/login.keychain-db` deve
listar um único `admin`. No Windows e no Linux, apague o `admin` antigo no gerenciador de
certificados do sistema ou do navegador e importe o `ca/clientes/admin.p12` novo.

As rotas da app estão em [`arquitetura.md`](arquitetura.md#rotas-da-app).

## Problemas comuns

| Sintoma | Causa provável | O que fazer |
|---|---|---|
| `openssl` reclama de opções desconhecidas | O `openssl` do sistema é LibreSSL ou OpenSSL 1.x | Instale o OpenSSL 3 pelo gerenciador de pacotes e confira com `openssl version` |
| Navegador mostra `NET::ERR_CERT_AUTHORITY_INVALID` | A raiz instalada é de uma CA antiga, recriada depois | Troque pela atual: no macOS, `./scripts/importar_raiz.sh`; nos outros, [Instalar a raiz pelo terminal](#instalar-a-raiz-pelo-terminal). Importe também o `admin.p12` novo (`./scripts/importar_admin.sh` no macOS), porque o antigo deixou de valer |
| `$'\r': command not found` ao rodar um script no WSL | O Git do Windows converteu as quebras de linha para CRLF | Clone o repositório dentro do WSL, ou rode `git config core.autocrlf input` e clone de novo |
| O navegador do Windows não encontra `intranet.rh-vertice.lab` | Falta a linha no hosts do Windows | Acrescente a linha em `C:\Windows\System32\drivers\etc\hosts` (passo 1) |
| A etapa 2 diz que a CA já existe | O `criar_ca.sh` não sobrescreve uma CA | Para recriar do zero, rode `./scripts/limpar.sh` |
| O Acesso às Chaves do macOS recusa o `admin.p12` dizendo que a senha está errada, mesmo com a senha certa | O macOS não abre o formato que o OpenSSL 3 usa por padrão no `.p12` (PBES2 com AES-256 e MAC SHA-256) | Gere uma cópia no formato antigo e importe essa cópia, como em [Importar o certificado do admin no macOS](#importar-o-certificado-do-admin-no-macos) |
| Todo certificado de cliente recebe 400, até o válido | A CRL venceu (7 dias) | Rode `./ca/gerar_crl.sh` e recarregue o nginx (comando abaixo) |
| Certificado novo do servidor não aparece | O nginx ainda usa o anterior | Recarregue o nginx |
| Reload logo depois de trocar o `cadeia.pem` falha com `PEM routines::bad end line` | No macOS e no Windows, o volume do Docker leva um instante para mostrar o arquivo novo ao contêiner, que lê o certificado cortado | Espere alguns segundos e recarregue de novo; até lá, o nginx continua com a configuração anterior |
| App não sobe: `CHAVE_SESSAO precisa ter 32 bytes` | Falta o `app/.env` ou a chave está vazia | Rode `./scripts/etapas/05-servidor-web.sh`, que cria o arquivo com chaves novas |
| `docker compose up` falha na porta 80 ou 443 | Outro serviço usa a porta | Pare o outro serviço |
| Login rápido demais depois de mudar o Argon2id | O usuário foi cadastrado com os parâmetros antigos | Faça login de novo: o primeiro login refaz o hash com os parâmetros novos |
| No Linux, a app não sobe e o log mostra `Permission denied` em `dados` | O seu usuário não tem o UID 1000, que é o da app no contêiner | `sudo chown -R 1000 app/dados` |
| A etapa seguinte diz que a anterior não passou | A verificação da etapa anterior teve algum `[falhou]` | Corrija a causa e rode a etapa anterior de novo |
| O nginx não sobe depois de um reload, com erro de chave | Alguém rodou `ca/emitir_servidor.sh` à parte e a chave nova não bate com o certificado | Rode `./scripts/etapas/03-certificados.sh` de novo e recarregue o nginx (comando abaixo) |
| Navegador força HTTPS em `localhost` na falha 7 | O HSTS ficou gravado para `localhost` | Use `http://127.0.0.1:8080` |

Para recarregar o nginx sem derrubar o contêiner:

```bash
docker compose exec nginx nginx -s reload
```

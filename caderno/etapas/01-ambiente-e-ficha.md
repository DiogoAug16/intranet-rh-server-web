# Etapa 1: ambiente e ficha

- Data e hora: 05/12/2026, 05:51
- Autor(es): Diogo Augusto e Lucas Ribeiro

## Objetivo

Organizar o repositório e anotar o que a ficha exige antes de gerar qualquer chave.

## O que a verificação precisa mostrar

- README com a ficha.
- Nenhuma chave no repositório.

## Parâmetros da Ficha 05

| Item | Valor |
|---|---|
| Domínio principal | intranet.rh-vertice.lab |
| SANs | intranet.rh-vertice.lab; rh.vertice.lab; localhost |
| Validade | Raiz 12 anos · Intermediária 6 anos · Servidor 180 dias · Cliente 60 dias |
| Assinatura | CAs: RSA 4096 · Servidor e cliente: ECDSA P-256 |
| TLS | Somente TLS 1.3 · Curvas X25519, secp256r1 · Suítes TLS_AES_128_GCM_SHA256, TLS_AES_256_GCM_SHA384 |
| Argon2id | ~500 ms · memória máx. 1 GiB · 2 threads |

## Hipótese

Esperamos que o `git status` liste só código, configuração e documentação, sem nenhum
arquivo de chave, porque o `.gitignore` bloqueia `*.key`, `*.p12`, `.env` e as pastas que os
scripts geram. O `git check-ignore` deve apontar uma regra do `.gitignore` para cada caminho de
chave e para o `app/.env`.

## Comandos

Para rodar a etapa, conferir a verificação e gravar a saída em `caderno/etapas/saidas/`:
`./scripts/etapas.sh 1`.

Rode a partir da raiz do repositório.

```bash
git init
cat .gitignore
git status --short

# Depois das etapas 2 e 3: o Git precisa ignorar todas as chaves e o .env
git check-ignore -v ca/raiz/raiz.key ca/intermediaria/intermediaria.key \
  servidor/certs/servidor.key ca/clientes/admin.p12 app/.env
git status --short
```

## Evidência

Saída de `./scripts/etapas.sh 1`. Os trechos abaixo vêm da saída sem edição; `[...]`
marca linhas omitidas.

```text
$ git status --short
 M .gitignore
 M README.md
 M app/Dockerfile
 M app/banco.py
 M app/config.py
 M app/main.py
 M app/medir_argon2.py
 M app/rotas/__init__.py
 M app/rotas/arquivos.py
 M app/rotas/contas.py
 M app/rotas/dependencias.py
 M app/seguranca/__init__.py
 M app/seguranca/cifragem.py
 M app/seguranca/senhas.py
 M app/seguranca/sessao.py
 M app/static/estilo.css
 M app/templates/index.html
 M ca/criar_ca.sh
 M ca/emitir_cliente.sh
 M ca/emitir_servidor.sh
 M ca/gerar_crl.sh
 M ca/revogar.sh
 M caderno/etapas/01-ambiente-e-ficha.md
 M caderno/etapas/02-ca.md
 M caderno/etapas/03-certificados.md
 M caderno/etapas/04-crl.md
 M caderno/etapas/05-servidor-web.md
 M caderno/etapas/06-login-argon2id.md
 M caderno/etapas/07-sessao.md
 M caderno/falhas/01-certificado-vencido-ou-san-errado.md
 M caderno/falhas/02-intermediaria-sem-restricoes.md
 M caderno/falhas/03-certificado-de-cliente-revogado.md
 M caderno/falhas/04-tls-antigo-e-suites-cbc.md
 M caderno/falhas/07-cookie-e-token-desprotegidos.md
 D "docs/Projeto_Servidor_Web_Seguro-af68f169d1ae48888d223849584c6c31 (1).pdf"
 M docs/arquitetura.md
 M docs/caderno.md
 M docs/falhas.md
 M docs/funcionamento.md
 M docs/instalacao.md
 M falhas/falha5_dicionario.py
 M falhas/falha6_nonce.py
 M requirements.txt
 M scripts/comum.sh
 M scripts/etapas.sh
 M scripts/limpar.sh
 D servidor/docker-compose.yml
 M servidor/nginx.conf
?? .dockerignore
?? .gitattributes
?? app/README.md
?? ca/README.md
?? caderno/README.md
?? caderno/etapas/saidas/etapa-01-20261205-051351.txt
?? caderno/etapas/saidas/etapa-01-20261205-055147.txt
?? caderno/etapas/saidas/etapa-02-20261205-051351.txt
?? caderno/etapas/saidas/etapa-03-20261205-051426.txt
?? caderno/etapas/saidas/etapa-04-20261205-051437.txt
?? caderno/etapas/saidas/etapa-05-20261205-051445.txt
?? caderno/etapas/saidas/etapa-06-20261205-051520.txt
?? compose.yaml
?? docs/README.md
?? docs/glossario.md
?? docs/referencias/
?? docs/scripts.md
?? falhas/README.md
?? scripts/README.md
?? servidor/README.md
?? tests/

$ git check-ignore -v ca/raiz/raiz.key ca/intermediaria/intermediaria.key servidor/certs/servidor.key ca/clientes/admin.p12 app/.env
.gitignore:5:ca/raiz/	ca/raiz/raiz.key
.gitignore:6:ca/intermediaria/	ca/intermediaria/intermediaria.key
.gitignore:8:servidor/certs/	servidor/certs/servidor.key
.gitignore:7:ca/clientes/	ca/clientes/admin.p12
.gitignore:4:.env	app/.env
```

Verificação automática do `etapas.sh`:

```text
== Verificação da etapa 1 ==
  [ok]     README com a tabela da Ficha 05
  [ok]     nenhuma chave, .p12 ou .env versionado
  [ok]     nenhuma chave, .p12 ou .env pendente no git status

Etapa 1 concluída: a verificação passou.
```

## Conclusão

A hipótese se confirmou. O `git status` lista só código, configuração, documentação, caderno e
scripts, sem nenhum arquivo de chave. Nesta execução, a CA e as chaves ainda não existiam, porque a
etapa 1 roda antes de qualquer chave ser gerada. Mesmo assim, o `git check-ignore` apontou a regra do
`.gitignore` para cada um dos cinco caminhos testados, incluindo o `app/.env`: as chaves das etapas
seguintes já nascem ignoradas. A verificação conferiu também que o README traz a tabela da Ficha 05
e que nenhuma chave, `.p12` ou `.env` está versionado.

# Caderno de laboratório

Registro cronológico do trabalho: uma entrada por etapa e por falha, com hipótese, comandos,
evidência e conclusão.

Nenhuma entrada registra chave privada ou senha. As senhas das CAs e do `.p12` só passam por
variáveis de ambiente, e a senha do usuário de teste aparece como `********`: os scripts a
mascaram no terminal e na saída gravada.

## Parte 1: etapas

| # | Entrada | Script |
|---|---|---|
| 1 | [Ambiente e ficha](etapas/01-ambiente-e-ficha.md) | `./scripts/etapas.sh 1` |
| 2 | [CA raiz e intermediária](etapas/02-ca.md) | `./scripts/etapas.sh 2` |
| 3 | [Certificados do servidor e do cliente](etapas/03-certificados.md) | `./scripts/etapas.sh 3` |
| 4 | [CRL](etapas/04-crl.md) | `./scripts/etapas.sh 4` |
| 5 | [Servidor web](etapas/05-servidor-web.md) | `./scripts/etapas.sh 5` |
| 6 | [Login com Argon2id](etapas/06-login-argon2id.md) | `./scripts/etapas.sh 6` |
| 7 | [Sessão](etapas/07-sessao.md) | `./scripts/etapas.sh 7` |
| 8 | [Dados em repouso](etapas/08-dados-em-repouso.md) | `./scripts/etapas.sh 8` |

## Parte 2: falhas

| # | Entrada | Como rodar |
|---|---|---|
| 1 | [Certificado vencido ou SAN errado](falhas/01-certificado-vencido-ou-san-errado.md) | `./scripts/falhas.sh 1`, na branch `falha-1` |
| 2 | [Intermediária sem pathLen e sem keyUsage](falhas/02-intermediaria-sem-restricoes.md) | `./scripts/falhas.sh 2`, na branch `falha-2` |
| 3 | [Certificado de cliente revogado](falhas/03-certificado-de-cliente-revogado.md) | `./scripts/falhas.sh 3`, na branch `falha-3` |
| 4 | [Versões antigas de TLS e suítes CBC](falhas/04-tls-antigo-e-suites-cbc.md) | `./scripts/falhas.sh 4`, na branch `falha-4` |
| 5 | [Senhas em MD5 e SHA-256 sem sal](falhas/05-md5-e-sha256-sem-sal.md) | `./scripts/falhas.sh 5` |
| 6 | [Nonce reutilizado no AEAD](falhas/06-nonce-reutilizado.md) | `./scripts/falhas.sh 6` |
| 7 | [Cookie e token desprotegidos](falhas/07-cookie-e-token-desprotegidos.md) | `./scripts/falhas.sh 7`, na branch `falha-7` |

## Outras pastas e arquivos

| Caminho | Conteúdo |
|---|---|
| [`modelo.md`](modelo.md) | Modelo para um registro extra |
| `etapas/saidas/` | Saídas gravadas pelo `etapas.sh`, uma por execução. O Git guarda só as que as entradas citam; as execuções novas ficam na máquina |
| `falhas/saidas/` | Saídas gravadas pelo `falhas.sh`, uma por execução. Mesma regra das etapas. A captura `.pcap` da falha 7 nunca vai para o Git, porque guarda a senha e o cookie em texto claro |
| `etapas/img/` e `falhas/img/` | Capturas de tela citadas nas evidências |

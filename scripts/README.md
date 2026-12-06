# Scripts

Scripts que rodam o laboratório e gravam as saídas no caderno. Rode todos a partir da raiz do
repositório. A descrição completa, com o que cada verificação confere, está em
[`docs/scripts.md`](../docs/scripts.md).

| Script | Uso | O que faz |
|---|---|---|
| `etapas.sh` | `./scripts/etapas.sh 1` a `8`, ou `todas` | Roda a etapa, confere a verificação item a item e grava a saída em `caderno/etapas/saidas/`. Recusa a etapa N se a N-1 não passou. Com `todas`, roda em sequência as que ainda não passaram e para na primeira que falhar |
| `falhas.sh` | `./scripts/falhas.sh 1` a `7` | Roda a falha inteira (injeção, evidência, correção e reteste) e grava a saída em `caderno/falhas/saidas/`. Desfaz a injeção no fim, também com Ctrl+C |
| `limpar.sh` | `./scripts/limpar.sh [--saidas]` | Derruba os contêineres e apaga CA, certificados, dados, `.env` e marcações, depois de pedir confirmação |
| `comum.sh` | carregado pelos outros | Funções compartilhadas: mostrar e rodar comandos, esperar a app e nomear as saídas |

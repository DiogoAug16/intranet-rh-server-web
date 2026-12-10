# Scripts

Scripts que rodam o laboratório e gravam as saídas no caderno. Rode todos a partir da raiz do
repositório. A descrição completa, com o que cada verificação confere, está em
[`docs/scripts.md`](../docs/scripts.md).

| Script | Uso | O que faz |
|---|---|---|
| `etapas/0N-*.sh` | `./scripts/etapas/01-ambiente-e-ficha.sh` … `08-dados-em-repouso.sh` | Um script por etapa, com o nome da entrada do caderno. Roda a etapa, confere a verificação item a item e grava a saída em `caderno/etapas/saidas/`. Recusa a etapa N se a N-1 não passou |
| `etapas/todas.sh` | `./scripts/etapas/todas.sh` | Roda em sequência as etapas que ainda não passaram e para na primeira que falhar |
| `falhas/0N-*.sh` | `./scripts/falhas/01-certificado-vencido-ou-san-errado.sh` … `07-cookie-e-token-desprotegidos.sh` | Um script por falha, com o nome da entrada do caderno. Roda a falha inteira (injeção, evidência, correção e reteste) e grava a saída em `caderno/falhas/saidas/`. Desfaz a injeção no fim, também com Ctrl+C |
| `falhas/todas.sh` | `./scripts/falhas/todas.sh` | Roda as sete falhas em sequência |
| `alterar_byte.sh` | `./scripts/alterar_byte.sh <usuário> <arquivo> [posição]` e `--desfazer` | Teste à mão da etapa 8: inverte um bit de um arquivo cifrado no disco, para o download falhar, e guarda o original para desfazer |
| `argon2_memoria.sh` | `./scripts/argon2_memoria.sh <MiB> [usuário]` | Etapa 6 na apresentação: muda a memória do Argon2id, mostra a previsão do tempo, mede o login e restaura o `senhas.py` |
| `importar_raiz.sh` | `./scripts/importar_raiz.sh` | Só no macOS: troca a `RH Vertice Raiz` do chaveiro do sistema pela `ca/raiz/raiz.crt` atual, para o navegador confiar no site depois de recriar a CA. Pede a senha do macOS |
| `importar_admin.sh` | `./scripts/importar_admin.sh` | Só no macOS: troca o `admin` do chaveiro de login pelo `ca/clientes/admin.p12` atual, para o navegador abrir o `/admin` |
| `limpar.sh` | `./scripts/limpar.sh [--saidas]` | Derruba os contêineres e apaga CA, certificados, dados, `.env` e marcações, depois de pedir confirmação |
| `comum.sh` | carregado pelos outros | Funções compartilhadas: mostrar e rodar comandos, esperar a app e nomear as saídas |
| `etapas/comum.sh` e `falhas/comum.sh` | carregados pelos scripts da pasta | O que é igual em todas as etapas (conferir e gravar a saída) e em todas as falhas (senhas da CA, reload do nginx e gravar a saída) |

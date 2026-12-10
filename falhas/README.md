# Falhas

Scripts Python das falhas controladas da Parte 2. O que é cada falha e como corrigi-la está em
[`docs/falhas.md`](../docs/falhas.md); os comandos completos ficam em
[`caderno/falhas/`](../caderno/falhas/). Os scripts usam o `.venv` do projeto.

| Script | Falha | O que faz | Como rodar |
|---|---|---|---|
| `falha2_cliente.py` | 2 | Conecta no site com o contexto TLS padrão do Python e com `VERIFY_X509_STRICT` (padrão a partir do 3.13), para mostrar o mesmo cliente aceitando e recusando a cadeia fraca | `./scripts/falhas/02-intermediaria-sem-restricoes.sh` |
| `falha5_dicionario.py` | 5 | Monta uma base sintética de 10 usuários e mede o ataque de dicionário contra MD5, SHA-256 sem sal e Argon2id | `./scripts/falhas/05-md5-e-sha256-sem-sal.sh` |
| `falha6_nonce.py` | 6 | Cifra duas mensagens com o mesmo nonce e recupera a segunda pelo XOR, sem a chave | `./scripts/falhas/06-nonce-reutilizado.sh` |
| `falha6_passo_a_passo.py` | 6 | Faz as mesmas contas do `falha6_nonce.py` uma por vez, com uma pausa entre elas e um byte por coluna: o fluxo de chave, os dois cifrados, o XOR, a recuperação de `m2` e a correção | `.venv/bin/python falhas/falha6_passo_a_passo.py` |
| `falha6_imagem.py` | 6 | Cifra dois desenhos com o mesmo nonce e grava a Figura 2 do caderno: os cifrados parecem ruído, e o XOR deles mostra os dois desenhos | `.venv/bin/python falhas/falha6_imagem.py` |
| `falha7_token.py` | 7 e etapa 7 | Troca o usuário dentro de um token de sessão e mantém a assinatura antiga | `python3 falhas/falha7_token.py "<cookie sessao>" outro_usuario` |

O `falha5_dicionario.py` importa o `PasswordHasher` de `app/seguranca/senhas.py`, então mede
sempre os parâmetros que a app usa.

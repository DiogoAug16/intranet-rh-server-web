# App

Intranet de RH em FastAPI: cadastro e login com Argon2id, sessão com token HMAC-SHA-256 e
documentos cifrados com AES-GCM. A app roda no Docker, atrás do nginx, e sobe na etapa 5 do
`./scripts/etapas.sh`. As rotas estão em [`docs/arquitetura.md`](../docs/arquitetura.md#rotas-da-app).

| Arquivo | O que faz |
|---|---|
| `main.py` | Cria a app FastAPI, serve `static/` e registra as rotas |
| `config.py` | Lê as chaves do `.env`, recusa chaves inválidas e define caminhos e limites |
| `banco.py` | SQLite com os usuários e os hashes das senhas |
| `paginas.py` | Templates Jinja e a página inicial, usada por mais de uma rota |
| `seguranca/senhas.py` | Argon2id: parâmetros, hash e conferência da senha (etapa 6) |
| `seguranca/sessao.py` | Criação e leitura do token de sessão com HMAC-SHA-256 (etapa 7) |
| `seguranca/cifragem.py` | AES-GCM com uma DEK por arquivo e a chave mestra (etapa 8) |
| `rotas/contas.py` | Início, cadastro, login e saída |
| `rotas/arquivos.py` | Upload e download dos documentos cifrados |
| `rotas/admin.py` | Área administrativa, protegida por mTLS no nginx |
| `rotas/dependencias.py` | Usuário logado, como dependência do FastAPI |
| `templates/` | Páginas HTML: `base.html`, `index.html` e `admin.html` |
| `static/estilo.css` | Tema "Fluent design" do catálogo de temas de UI, com paleta azul |
| `medir_argon2.py` | Mede os parâmetros do Argon2id dentro do contêiner (etapa 6) |
| `Dockerfile` | Imagem Python 3.12 com a app e o uvicorn, rodando como usuário sem privilégios |
| `.env.example` | As variáveis que a app precisa, sem valores |

Dois itens desta pasta ficam fora do Git: o `.env`, com `CHAVE_SESSAO` e `CHAVE_MESTRA`, e a
pasta `dados/`, com o banco SQLite e os documentos cifrados.

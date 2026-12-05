"""App mínima da Ficha 05, em FastAPI.

Etapa 6: cadastro e login com Argon2id.
Etapa 7: cookie de sessão com token assinado por HMAC-SHA-256.
Etapa 8: arquivos cifrados com AES-GCM, uma chave (DEK) por arquivo.

As rotas usam "def" comum: o FastAPI roda cada uma numa thread separada, então os
~500 ms do Argon2id não travam as outras requisições.
"""
import base64
import hashlib
import hmac
import json
import os
import re
import sqlite3
import time
from contextlib import contextmanager
from pathlib import Path
from typing import Annotated

from argon2 import PasswordHasher
from argon2.exceptions import VerifyMismatchError
from cryptography.exceptions import InvalidTag
from cryptography.hazmat.primitives.ciphers.aead import AESGCM
from fastapi import Cookie, FastAPI, Form, Header, HTTPException, Request, UploadFile
from fastapi.responses import PlainTextResponse, RedirectResponse, Response
from fastapi.templating import Jinja2Templates

# Parâmetros escolhidos com medir_argon2.py (meta da ficha: ~500 ms, até 1 GiB, 2 threads).
# t=4, m=512 MiB, p=2 deu ~500 ms no contêiner num Apple M4; em outra máquina, meça de novo.
# O salt é aleatório e o hash já guarda t, m e p, ex.: $argon2id$v=19$m=524288,t=4,p=2$<salt>$<hash>
ph = PasswordHasher(time_cost=4, memory_cost=512 * 1024, parallelism=2)
HASH_FALSO = ph.hash("usuario-inexistente")

def carregar_chave(nome):
    """Lê uma chave de 32 bytes em hexadecimal do ambiente (app/.env, fora do Git)."""
    try:
        chave = bytes.fromhex(os.environ.get(nome, ""))
    except ValueError:
        chave = b""
    # Uma chave vazia ou curta deixaria qualquer um forjar tokens, então a app nem sobe
    if len(chave) != 32:
        raise SystemExit(f"{nome} precisa ter 32 bytes em hexadecimal. Gere com: openssl rand -hex 32")
    return chave


CHAVE_SESSAO = carregar_chave("CHAVE_SESSAO")
CHAVE_MESTRA = carregar_chave("CHAVE_MESTRA")
VALIDADE_SESSAO = 30 * 60  # segundos
TAMANHO_MAXIMO = 10 * 1024 * 1024  # 10 MiB por upload

DADOS = Path("dados")
ARQUIVOS = DADOS / "arquivos"
ARQUIVOS.mkdir(parents=True, exist_ok=True)

# Sem /docs, /redoc e /openapi.json: a intranet não precisa expor a descrição da API
app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None)
templates = Jinja2Templates(directory="templates")


@contextmanager
def banco():
    """Abre o SQLite, faz commit no fim do bloco (ou rollback se der erro) e fecha a conexão."""
    con = sqlite3.connect(DADOS / "usuarios.db")
    try:
        with con:
            yield con
    finally:
        con.close()


with banco() as con:
    con.execute("CREATE TABLE IF NOT EXISTS usuarios (nome TEXT PRIMARY KEY, hash TEXT NOT NULL)")


def nome_seguro(nome):
    """Troca tudo que não for letra, número, ponto, _ ou - por _, para o nome não sair da pasta."""
    return re.sub(r"[^A-Za-z0-9_.-]", "_", nome).lstrip(".")


# ---------- Sessão (etapa 7) ----------

def assinar(corpo):
    return hmac.new(CHAVE_SESSAO, corpo.encode(), hashlib.sha256).hexdigest()


def criar_token(usuario):
    dados = json.dumps({"usuario": usuario, "exp": int(time.time()) + VALIDADE_SESSAO})
    corpo = base64.urlsafe_b64encode(dados.encode()).decode()
    return f"{corpo}.{assinar(corpo)}"


def ler_token(token):
    """Devolve o usuário do token, ou None se a assinatura não confere ou se o token expirou."""
    try:
        corpo, assinatura = token.split(".")
    except ValueError:
        return None
    # compare_digest leva o mesmo tempo com acerto ou erro, então o tempo de resposta não revela a assinatura
    if not hmac.compare_digest(assinar(corpo), assinatura):
        return None
    dados = json.loads(base64.urlsafe_b64decode(corpo))
    if dados["exp"] < time.time():
        return None
    return dados["usuario"]


def exigir_login(sessao):
    usuario = ler_token(sessao)
    if not usuario:
        raise HTTPException(status_code=401)
    return usuario


def pagina(request, sessao, msg=None, status_code=200):
    usuario = ler_token(sessao)
    arquivos = sorted(p.stem for p in (ARQUIVOS / usuario).glob("*.bin")) if usuario else []
    contexto = {"usuario": usuario, "arquivos": arquivos, "msg": msg}
    return templates.TemplateResponse(request, "index.html", contexto, status_code=status_code)


# ---------- Cadastro e login (etapa 6) ----------

@app.get("/")
def inicio(request: Request, sessao: Annotated[str, Cookie()] = ""):
    return pagina(request, sessao)


@app.post("/cadastro")
def cadastro(request: Request, usuario: Annotated[str, Form()], senha: Annotated[str, Form()]):
    # O nome vira nome de pasta em dados/arquivos, por isso só aceitamos caracteres seguros
    if not re.fullmatch(r"[a-z0-9_]{3,32}", usuario):
        return pagina(request, "", "Usuário: de 3 a 32 caracteres entre a-z, 0-9 e _", 400)
    if len(senha) < 8:
        return pagina(request, "", "A senha precisa ter pelo menos 8 caracteres", 400)
    try:
        with banco() as con:
            con.execute("INSERT INTO usuarios VALUES (?, ?)", (usuario, ph.hash(senha)))
    except sqlite3.IntegrityError:
        return pagina(request, "", "Usuário já existe", 400)
    return pagina(request, "", "Cadastro feito, agora faça login")


@app.post("/login")
def login(request: Request, usuario: Annotated[str, Form()], senha: Annotated[str, Form()]):
    with banco() as con:
        linha = con.execute("SELECT hash FROM usuarios WHERE nome = ?", (usuario,)).fetchone()
    try:
        # Usuário inexistente também passa pelo Argon2id, assim o tempo não revela quem existe
        ph.verify(linha[0] if linha else HASH_FALSO, senha)
    except VerifyMismatchError:
        linha = None
    if not linha:
        return pagina(request, "", "Usuário ou senha inválidos", 401)

    # 303 faz o navegador seguir o redirecionamento com GET
    resposta = RedirectResponse(request.url_for("inicio"), status_code=303)
    resposta.set_cookie("sessao", criar_token(usuario), max_age=VALIDADE_SESSAO,
                        secure=True, httponly=True, samesite="strict")
    return resposta


@app.get("/sair")
def sair(request: Request):
    resposta = RedirectResponse(request.url_for("inicio"), status_code=303)
    resposta.delete_cookie("sessao")
    return resposta


# ---------- Arquivos cifrados (etapa 8) ----------
# Formato no disco: nonce_dek | DEK cifrada + tag | nonce | arquivo cifrado + tag (16 bytes no fim)
TAM_NONCE = 12
TAM_DEK_CIFRADA = 32 + 16  # DEK de 256 bits + tag do GCM


@app.post("/upload")
def upload(request: Request, arquivo: UploadFile, sessao: Annotated[str, Cookie()] = ""):
    usuario = exigir_login(sessao)
    nome = nome_seguro(arquivo.filename or "")
    if not nome:
        raise HTTPException(status_code=400)
    conteudo = arquivo.file.read(TAMANHO_MAXIMO + 1)
    if len(conteudo) > TAMANHO_MAXIMO:
        raise HTTPException(status_code=413)

    dek = AESGCM.generate_key(bit_length=256)  # chave nova só para este arquivo
    nonce = os.urandom(TAM_NONCE)  # nonce novo a cada cifragem
    cifrado = AESGCM(dek).encrypt(nonce, conteudo, None)  # a tag vem nos 16 bytes finais

    nonce_dek = os.urandom(TAM_NONCE)
    dek_cifrada = AESGCM(CHAVE_MESTRA).encrypt(nonce_dek, dek, None)

    pasta = ARQUIVOS / usuario
    pasta.mkdir(exist_ok=True)
    (pasta / f"{nome}.bin").write_bytes(nonce_dek + dek_cifrada + nonce + cifrado)
    return RedirectResponse(request.url_for("inicio"), status_code=303)


@app.get("/download/{nome}")
def download(nome: str, sessao: Annotated[str, Cookie()] = ""):
    usuario = exigir_login(sessao)
    caminho = ARQUIVOS / usuario / f"{nome}.bin"
    if nome != nome_seguro(nome) or not caminho.exists():
        raise HTTPException(status_code=404)

    dados = caminho.read_bytes()
    fim_dek = TAM_NONCE + TAM_DEK_CIFRADA
    nonce_dek, dek_cifrada = dados[:TAM_NONCE], dados[TAM_NONCE:fim_dek]
    nonce, cifrado = dados[fim_dek:fim_dek + TAM_NONCE], dados[fim_dek + TAM_NONCE:]
    try:
        dek = AESGCM(CHAVE_MESTRA).decrypt(nonce_dek, dek_cifrada, None)
        # decrypt confere a tag antes de devolver qualquer byte; um byte alterado gera InvalidTag
        conteudo = AESGCM(dek).decrypt(nonce, cifrado, None)
    except InvalidTag:
        return PlainTextResponse("Arquivo alterado ou corrompido, download bloqueado", status_code=500)
    return Response(conteudo, media_type="application/octet-stream",
                    headers={"Content-Disposition": f'attachment; filename="{nome}"'})


# ---------- Admin (protegido por mTLS no nginx) ----------

@app.get("/admin")
def admin(request: Request, x_cliente_dn: Annotated[str | None, Header()] = None):
    # O nginx só preenche X-Cliente-DN quando o certificado de cliente foi validado
    if not x_cliente_dn:
        raise HTTPException(status_code=403)
    with banco() as con:
        usuarios = [linha[0] for linha in con.execute("SELECT nome FROM usuarios ORDER BY nome")]
    return templates.TemplateResponse(request, "admin.html", {"dn": x_cliente_dn, "usuarios": usuarios})

"""Cria a app FastAPI e registra as rotas.

As rotas usam "def" comum: o FastAPI roda cada uma numa thread, e os ~500 ms do Argon2id
não travam as outras requisições.
"""
from fastapi import FastAPI
from fastapi.exceptions import RequestValidationError
from fastapi.staticfiles import StaticFiles
from starlette.exceptions import HTTPException

import banco
from config import ARQUIVOS, TAMANHO_MAXIMO
from paginas import pagina_inicial
from rotas import admin, arquivos, contas
from rotas.dependencias import usuario_atual

MENSAGENS = {
    400: "Nome de arquivo inválido",
    401: "Sua sessão expirou ou você não entrou. Faça login para continuar",
    403: "Acesso negado",
    404: "Página ou arquivo não encontrado",
    413: f"O arquivo passa de {TAMANHO_MAXIMO // 2**20} MiB",
    422: "Preencha todos os campos do formulário",
    500: "Arquivo alterado ou corrompido, download bloqueado",
}

ARQUIVOS.mkdir(parents=True, exist_ok=True)
banco.criar_tabela()

# Sem /docs, /redoc e /openapi.json: a intranet não expõe a descrição da API
app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None)
app.mount("/static", StaticFiles(directory="static"), name="static")
app.include_router(contas.router)
app.include_router(arquivos.router)
app.include_router(admin.router)


@app.exception_handler(HTTPException)
def erro_http(request, exc):
    usuario = usuario_atual(request.cookies.get("sessao", ""))
    msg = MENSAGENS.get(exc.status_code, "Não foi possível atender o pedido")
    return pagina_inicial(request, usuario, msg, exc.status_code)


# Campo faltando no formulário: mesma página de erro, no lugar do JSON padrão do FastAPI
@app.exception_handler(RequestValidationError)
def erro_formulario(request, exc):
    return erro_http(request, HTTPException(status_code=422))

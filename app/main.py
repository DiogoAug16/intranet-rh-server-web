"""Intranet RH Vértice (Ficha 05): cria a app FastAPI e registra as rotas.

As rotas usam "def" comum: o FastAPI roda cada uma numa thread separada, então os
~500 ms do Argon2id não travam as outras requisições.
"""
from fastapi import FastAPI
from fastapi.staticfiles import StaticFiles

import banco
from config import ARQUIVOS
from rotas import admin, arquivos, contas

ARQUIVOS.mkdir(parents=True, exist_ok=True)
banco.criar_tabela()

# Sem /docs, /redoc e /openapi.json: a intranet não precisa expor a descrição da API
app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None)
app.mount("/static", StaticFiles(directory="static"), name="static")
app.include_router(contas.router)
app.include_router(arquivos.router)
app.include_router(admin.router)

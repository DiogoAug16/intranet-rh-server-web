"""Página inicial, cadastro, login e saída (etapas 6 e 7)."""
import re
import sqlite3
from typing import Annotated

from fastapi import APIRouter, Depends, Form, Request
from fastapi.responses import RedirectResponse

import banco
from config import VALIDADE_SESSAO
from paginas import pagina_inicial
from rotas.dependencias import usuario_atual
from seguranca.senhas import conferir_senha, gerar_hash, precisa_rehash
from seguranca.sessao import criar_token

router = APIRouter()


@router.get("/")
def inicio(request: Request, usuario: Annotated[str | None, Depends(usuario_atual)]):
    return pagina_inicial(request, usuario)


@router.post("/cadastro")
def cadastro(request: Request, usuario: Annotated[str, Form()], senha: Annotated[str, Form()]):
    # O nome vira nome de pasta em dados/arquivos, por isso só aceitamos caracteres seguros
    if not re.fullmatch(r"[a-z0-9_]{3,32}", usuario):
        return pagina_inicial(request, None, "Usuário: de 3 a 32 caracteres entre a-z, 0-9 e _", 400)
    if len(senha) < 8:
        return pagina_inicial(request, None, "A senha precisa ter pelo menos 8 caracteres", 400)
    try:
        banco.inserir_usuario(usuario, gerar_hash(senha))
    except sqlite3.IntegrityError:
        return pagina_inicial(request, None, "Usuário já existe", 400)
    return pagina_inicial(request, None, "Cadastro feito, agora faça login")


@router.post("/login")
def login(request: Request, usuario: Annotated[str, Form()], senha: Annotated[str, Form()]):
    hash_salvo = banco.buscar_hash(usuario)
    if not conferir_senha(hash_salvo, senha):
        return pagina_inicial(request, None, "Usuário ou senha inválidos", 401)
    if precisa_rehash(hash_salvo):
        banco.atualizar_hash(usuario, gerar_hash(senha))

    resposta = RedirectResponse(request.url_for("inicio"), status_code=303)
    resposta.set_cookie("sessao", criar_token(usuario), max_age=VALIDADE_SESSAO,
                        secure=True, httponly=True, samesite="strict")
    return resposta


@router.get("/sair")
def sair(request: Request):
    resposta = RedirectResponse(request.url_for("inicio"), status_code=303)
    resposta.delete_cookie("sessao")
    return resposta

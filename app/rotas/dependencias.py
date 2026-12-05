"""Dependências das rotas: quem está logado."""
from typing import Annotated

from fastapi import Cookie, Depends, HTTPException

from seguranca.sessao import ler_token


def usuario_atual(sessao: Annotated[str, Cookie()] = ""):
    """Usuário do cookie de sessão, ou None se não há sessão válida."""
    return ler_token(sessao)


def exigir_login(usuario: Annotated[str | None, Depends(usuario_atual)]):
    if not usuario:
        raise HTTPException(status_code=401)
    return usuario

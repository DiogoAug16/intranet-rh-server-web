"""Área administrativa, protegida por mTLS no nginx."""
from typing import Annotated

from fastapi import APIRouter, Header, HTTPException, Request

import banco
from paginas import templates

router = APIRouter()


@router.get("/admin")
def admin(request: Request, x_cliente_dn: Annotated[str | None, Header()] = None):
    # O nginx só preenche X-Cliente-DN quando o certificado de cliente foi validado
    if not x_cliente_dn:
        raise HTTPException(status_code=403)
    contexto = {"dn": x_cliente_dn, "usuarios": banco.listar_usuarios()}
    return templates.TemplateResponse(request, "admin.html", contexto)

"""Upload e download de arquivos cifrados (etapa 8)."""
import re
from typing import Annotated

from cryptography.exceptions import InvalidTag
from fastapi import APIRouter, Depends, HTTPException, Request, UploadFile
from fastapi.responses import PlainTextResponse, RedirectResponse, Response

from config import ARQUIVOS, TAMANHO_MAXIMO
from rotas.dependencias import exigir_login
from seguranca.cifragem import cifrar, decifrar

router = APIRouter()
UsuarioLogado = Annotated[str, Depends(exigir_login)]


def nome_seguro(nome):
    """Troca tudo que não for letra, número, ponto, _ ou - por _, para o nome não sair da pasta."""
    return re.sub(r"[^A-Za-z0-9_.-]", "_", nome).lstrip(".")


@router.post("/upload")
def upload(request: Request, arquivo: UploadFile, usuario: UsuarioLogado):
    nome = nome_seguro(arquivo.filename or "")
    if not nome:
        raise HTTPException(status_code=400)
    conteudo = arquivo.file.read(TAMANHO_MAXIMO + 1)
    if len(conteudo) > TAMANHO_MAXIMO:
        raise HTTPException(status_code=413)

    pasta = ARQUIVOS / usuario
    pasta.mkdir(exist_ok=True)
    (pasta / f"{nome}.bin").write_bytes(cifrar(conteudo))
    return RedirectResponse(request.url_for("inicio"), status_code=303)


@router.get("/download/{nome}")
def download(nome: str, usuario: UsuarioLogado):
    caminho = ARQUIVOS / usuario / f"{nome}.bin"
    if nome != nome_seguro(nome) or not caminho.exists():
        raise HTTPException(status_code=404)
    try:
        conteudo = decifrar(caminho.read_bytes())
    except InvalidTag:
        return PlainTextResponse("Arquivo alterado ou corrompido, download bloqueado", status_code=500)
    return Response(conteudo, media_type="application/octet-stream",
                    headers={"Content-Disposition": f'attachment; filename="{nome}"'})

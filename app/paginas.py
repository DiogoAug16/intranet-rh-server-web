"""Templates Jinja e a página inicial, que mais de uma rota devolve."""
from fastapi.templating import Jinja2Templates

from config import ARQUIVOS

templates = Jinja2Templates(directory="templates")


def pagina_inicial(request, usuario, msg=None, status_code=200):
    arquivos = sorted(p.stem for p in (ARQUIVOS / usuario).glob("*.bin")) if usuario else []
    contexto = {"usuario": usuario, "arquivos": arquivos, "msg": msg, "erro": status_code >= 400}
    return templates.TemplateResponse(request, "index.html", contexto, status_code=status_code)

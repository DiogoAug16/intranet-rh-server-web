"""Token de sessão assinado com HMAC-SHA-256 (etapa 7)."""
import base64
import hashlib
import hmac
import json
import time

from config import CHAVE_SESSAO, VALIDADE_SESSAO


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
    # compare_digest não revela pelo tempo de resposta onde a assinatura difere
    # Em bytes: com str, um caractere não ASCII no cookie faria o compare_digest lançar TypeError
    if not hmac.compare_digest(assinar(corpo).encode(), assinatura.encode()):
        return None
    dados = json.loads(base64.urlsafe_b64decode(corpo))
    if dados["exp"] < time.time():
        return None
    return dados["usuario"]

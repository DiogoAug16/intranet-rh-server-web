"""Falha 2: o mesmo cliente Python aceita ou recusa a cadeia conforme as regras de validação.

Conecta em intranet.rh-vertice.lab duas vezes: com o contexto padrão desta versão do Python e
com VERIFY_X509_STRICT, que vem ligado por padrão a partir do Python 3.13. Só usa a biblioteca
padrão. Uso: python3 falhas/falha2_cliente.py
"""
import platform
import socket
import ssl
from pathlib import Path

HOST = "intranet.rh-vertice.lab"
RAIZ = Path(__file__).resolve().parent.parent / "ca" / "raiz" / "raiz.crt"


def conectar(ctx):
    try:
        with ctx.wrap_socket(socket.create_connection((HOST, 443)), server_hostname=HOST):
            return "aceitou"
    except ssl.SSLCertVerificationError as e:
        return f"recusou ({e.verify_message})"


padrao = ssl.create_default_context(cafile=str(RAIZ))
estrito = ssl.create_default_context(cafile=str(RAIZ))
estrito.verify_flags |= ssl.VERIFY_X509_STRICT

ligado = "sim" if padrao.verify_flags & ssl.VERIFY_X509_STRICT else "não"
print(f"Python {platform.python_version()} (VERIFY_X509_STRICT no padrão: {ligado})")
print("Contexto padrão:         ", conectar(padrao))
print("Com VERIFY_X509_STRICT:  ", conectar(estrito))

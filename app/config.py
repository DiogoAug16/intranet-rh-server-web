"""Configuração da app: chaves do .env, caminhos e limites."""
import os
from pathlib import Path


def carregar_chave(nome):
    """Lê uma chave de 32 bytes em hexadecimal do ambiente (app/.env, fora do Git)."""
    try:
        chave = bytes.fromhex(os.environ.get(nome, ""))
    except ValueError:
        chave = b""
    # Uma chave vazia ou curta deixaria qualquer um forjar tokens, então a app nem sobe
    if len(chave) != 32:
        raise SystemExit(f"{nome} precisa ter 32 bytes em hexadecimal. Gere com: openssl rand -hex 32")
    return chave


CHAVE_SESSAO = carregar_chave("CHAVE_SESSAO")
CHAVE_MESTRA = carregar_chave("CHAVE_MESTRA")

VALIDADE_SESSAO = 30 * 60  # segundos
TAMANHO_MAXIMO = 10 * 1024 * 1024  # 10 MiB por upload

DADOS = Path("dados")
ARQUIVOS = DADOS / "arquivos"

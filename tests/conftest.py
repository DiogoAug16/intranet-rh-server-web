"""Chaves só para os testes e a pasta app/ no caminho de import."""
import os
import sys
from pathlib import Path

os.environ.setdefault("CHAVE_SESSAO", "11" * 32)
os.environ.setdefault("CHAVE_MESTRA", "22" * 32)
sys.path.insert(0, str(Path(__file__).parent.parent / "app"))

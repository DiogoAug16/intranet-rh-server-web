"""Falha 5: mede um ataque de dicionário contra MD5, SHA-256 sem sal e Argon2id, numa base sintética."""
import hashlib
import random
import sys
import time
from pathlib import Path

from argon2.exceptions import VerifyMismatchError

# O mesmo PasswordHasher da app, para o ataque medir os parâmetros que a app usa
sys.path.insert(0, str(Path(__file__).parent.parent / "app"))
from seguranca.senhas import ph  # noqa: E402

PALAVRAS = ["senha", "admin", "brasil", "vertice", "rh", "qwerty", "futebol", "amor", "flamengo", "palmeiras",
            "corinthians", "abc", "mudar", "bemvindo", "intranet", "teste", "login", "empresa", "familia", "jesus"]
# 20 mil candidatos: cada palavra seguida de 0 a 999, ex.: brasil123
DICIONARIO = [p + str(n) for p in PALAVRAS for n in range(1000)]

random.seed(5)
senhas = [random.choice(DICIONARIO) for _ in range(10)]  # 10 funcionários fictícios


def ataque_sem_sal(nome, funcao):
    vazados = {funcao(s.encode()).hexdigest() for s in senhas}
    inicio = time.perf_counter()
    # Sem sal, cada hash calculado é comparado com a base inteira de uma vez
    achadas = [c for c in DICIONARIO if funcao(c.encode()).hexdigest() in vazados]
    segundos = time.perf_counter() - inicio
    print(f"{nome:12} {len(DICIONARIO) / segundos:>12,.0f} tentativas/s · "
          f"{len(achadas)} senhas achadas em {segundos:.3f} s")


def ataque_argon2(tentativas=10):
    # Com sal, o atacante precisa repetir o ataque para cada usuário
    vazado = ph.hash(senhas[0])
    inicio = time.perf_counter()
    for candidato in DICIONARIO[:tentativas]:
        try:
            ph.verify(vazado, candidato)
        except VerifyMismatchError:
            pass
    taxa = tentativas / (time.perf_counter() - inicio)
    horas = len(DICIONARIO) / taxa / 3600
    print(f"{'Argon2id':12} {taxa:>12,.1f} tentativas/s · dicionário inteiro levaria {horas:.1f} h por usuário")


ataque_sem_sal("MD5", hashlib.md5)
ataque_sem_sal("SHA-256", hashlib.sha256)
ataque_argon2()

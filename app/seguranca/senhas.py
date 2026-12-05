"""Senhas com Argon2id (etapa 6)."""
import threading

from argon2 import PasswordHasher
from argon2.exceptions import VerifyMismatchError

# Medidos com medir_argon2.py: 492 ms no contêiner (meta da ficha: ~500 ms). Em outra máquina, meça de novo.
ph = PasswordHasher(time_cost=4, memory_cost=512 * 1024, parallelism=2)
HASH_FALSO = ph.hash("usuario-inexistente")

# Cada hash ocupa até 1 GiB (limite da ficha): um por vez, senão logins simultâneos estouram a memória
um_por_vez = threading.Lock()


def gerar_hash(senha):
    with um_por_vez:
        return ph.hash(senha)


def conferir_senha(hash_salvo, senha):
    try:
        # Usuário inexistente também passa pelo Argon2id, assim o tempo não revela quem existe
        with um_por_vez:
            ph.verify(hash_salvo or HASH_FALSO, senha)
    except VerifyMismatchError:
        return False
    return hash_salvo is not None


def precisa_rehash(hash_salvo):
    """True se o hash foi feito com parâmetros diferentes dos atuais."""
    return ph.check_needs_rehash(hash_salvo)

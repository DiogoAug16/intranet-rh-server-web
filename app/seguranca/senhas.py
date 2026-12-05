"""Senhas com Argon2id (etapa 6)."""
from argon2 import PasswordHasher
from argon2.exceptions import VerifyMismatchError

# Parâmetros escolhidos com medir_argon2.py (meta da ficha: ~500 ms, até 1 GiB, 2 threads).
# t=1, m=1 GiB, p=1 deu 497 ms no contêiner num Apple M4; em outra máquina, meça de novo.
# O salt é aleatório e o hash já guarda t, m e p, ex.: $argon2id$v=19$m=1048576,t=1,p=1$<salt>$<hash>
ph = PasswordHasher(time_cost=1, memory_cost=1024 * 1024, parallelism=1)
HASH_FALSO = ph.hash("usuario-inexistente")


def gerar_hash(senha):
    return ph.hash(senha)


def conferir_senha(hash_salvo, senha):
    """True se a senha confere com o hash. Sem hash (usuário inexistente), devolve False."""
    try:
        # Usuário inexistente também passa pelo Argon2id, assim o tempo não revela quem existe
        ph.verify(hash_salvo or HASH_FALSO, senha)
    except VerifyMismatchError:
        return False
    return hash_salvo is not None

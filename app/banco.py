"""Banco SQLite com os usuários e os hashes das senhas."""
import sqlite3
from contextlib import contextmanager

from config import DADOS


@contextmanager
def banco():
    """Commit (ou rollback) no fim do bloco; o "with con" do sqlite3 não fecha a conexão sozinho."""
    con = sqlite3.connect(DADOS / "usuarios.db")
    try:
        with con:
            yield con
    finally:
        con.close()


def criar_tabela():
    with banco() as con:
        con.execute("CREATE TABLE IF NOT EXISTS usuarios (nome TEXT PRIMARY KEY, hash TEXT NOT NULL)")


def buscar_hash(usuario):
    with banco() as con:
        linha = con.execute("SELECT hash FROM usuarios WHERE nome = ?", (usuario,)).fetchone()
    return linha[0] if linha else None


def inserir_usuario(usuario, hash_senha):
    with banco() as con:
        con.execute("INSERT INTO usuarios VALUES (?, ?)", (usuario, hash_senha))


def atualizar_hash(usuario, hash_senha):
    with banco() as con:
        con.execute("UPDATE usuarios SET hash = ? WHERE nome = ?", (hash_senha, usuario))


def listar_usuarios():
    with banco() as con:
        return [linha[0] for linha in con.execute("SELECT nome FROM usuarios ORDER BY nome")]

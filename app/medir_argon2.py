"""Etapa 6.2: mede o Argon2id com várias combinações de t, m e p e indica a mais próxima da meta.

Ficha 05: meta ~500 ms, memória até 1 GiB, até 2 threads.
A saída já sai em tabela Markdown para colar no caderno.
"""
import os
import platform
import statistics
import time

from argon2 import PasswordHasher

META_MS = 500
RODADAS = 20

print(f"Hardware: {platform.platform()} · {os.cpu_count()} núcleos · {RODADAS} rodadas por combinação\n")
print("| t | m (MiB) | p | mediana (ms) | mín (ms) | máx (ms) |")
print("|---|---|---|---|---|---|")

resultados = []
for m in (256, 512, 1024):
    for t in (1, 2, 3, 4):
        for p in (1, 2):
            ph = PasswordHasher(time_cost=t, memory_cost=m * 1024, parallelism=p)
            tempos = []
            for _ in range(RODADAS):
                inicio = time.perf_counter()
                ph.hash("senha de teste")
                tempos.append((time.perf_counter() - inicio) * 1000)
            mediana = statistics.median(tempos)
            resultados.append((t, m, p, mediana))
            print(f"| {t} | {m} | {p} | {mediana:.0f} | {min(tempos):.0f} | {max(tempos):.0f} |", flush=True)

t, m, p, mediana = min(resultados, key=lambda r: abs(r[3] - META_MS))
print(f"\nMais próxima de {META_MS} ms: t={t}, m={m} MiB, p={p} ({mediana:.0f} ms)")
print(f"Em app/seguranca/senhas.py: PasswordHasher(time_cost={t}, memory_cost={m} * 1024, parallelism={p})")

# Mesma senha, dois hashes diferentes, porque cada hash usa um salt aleatório
ph = PasswordHasher(time_cost=t, memory_cost=m * 1024, parallelism=p)
print("\n" + ph.hash("mesma senha") + "\n" + ph.hash("mesma senha"))

# Caderno de laboratório

A pasta `caderno/` guarda um arquivo Markdown por etapa ou falha, em ordem cronológica. É a
nossa principal evidência de que executamos tudo nas próprias máquinas, e o professor consulta
o caderno na arguição. Cada etapa e cada falha já tem o seu arquivo, em `caderno/etapas/` (01 a 08) e
`caderno/falhas/` (01 a 07), com os comandos exatos. Para um registro extra, copie
`caderno/modelo.md`. Cada entrada traz:

- etapa, data, hora e autor;
- a hipótese, escrita antes de executar;
- os comandos exatos;
- a evidência (saída do terminal ou captura de tela);
- a conclusão: a hipótese se confirmou, e por quê;
- nas falhas, a correção e o reteste.

Mascare chaves privadas e senhas em qualquer saída colada no caderno.

Dois scripts rodam os comandos e gravam a saída em `caderno/etapas/saidas/` e
`caderno/falhas/saidas/`, com data e hora no topo.
Cada execução gera um arquivo novo, então o histórico fica cronológico. Copie da saída para a
seção Evidência da entrada:

```bash
./scripts/etapas.sh 1   # etapas 1 a 8, na ordem
./scripts/falhas.sh 5   # falhas 5 e 6
```

O `etapas.sh` segue a regra do enunciado: as etapas rodam na ordem, e cada uma só termina quando
a verificação passa. Depois dos comandos, ele confere cada item da verificação da etapa e mostra
`[ok]` ou `[falhou]`. A etapa só fica marcada como concluída quando todos os itens passam, e a
etapa seguinte só roda depois disso. A marcação fica em `caderno/etapas/saidas/.etapa-N.ok`, fora do Git,
porque cada integrante precisa rodar as etapas na própria máquina.

Os scripts não gravam senhas nem o conteúdo das chaves: o OpenSSL pede as senhas direto no
terminal, e as chaves do `app/.env` não aparecem na saída. As falhas 1, 2, 3, 4 e 7 pedem uma
branch própria, edição de arquivos, navegador ou Wireshark, então seguem os comandos da entrada.

# Etapa 8: dados em repouso

- Data e hora: 05/12/2026, 00:42
- Autor(es): Diogo Augusto e Lucas Ribeiro

## Objetivo

Garantir que quem obtiver o disco do servidor não consiga ler nem alterar os arquivos sem ser
detectado.

## O que a verificação precisa mostrar

- Um byte alterado faz o download falhar.
- O conteúdo em disco é ilegível.

## Hipótese

Esperamos que o `.bin` não contenha o texto do holerite (`grep -c` igual a 0), porque a app
grava só o conteúdo cifrado. Dois envios do mesmo arquivo devem gerar bytes diferentes no disco,
já que cada upload usa uma DEK e um nonce novos. O download do arquivo íntegro deve devolver o
texto original. Depois de inverter um bit do último byte, a tag do GCM não deve conferir e a app
deve recusar o download com status 500.

## Comandos

Para rodar a etapa, conferir a verificação e gravar a saída em `caderno/etapas/saidas/`:
`./scripts/etapas.sh 8`.

Rode a partir da raiz do repositório, com o usuário `teste1` da etapa 6 já cadastrado.

```bash
URL=https://intranet.rh-vertice.lab
curl -s -o /dev/null -c /tmp/sessao.txt --cacert ca/raiz/raiz.crt -d "usuario=teste1&senha=senha12345" $URL/login
printf "Holerite sintetico de teste1: 5000 reais" > /tmp/holerite.txt

# Upload
curl -s -o /dev/null -w "upload: %{http_code}\n" -b /tmp/sessao.txt --cacert ca/raiz/raiz.crt \
  -F "arquivo=@/tmp/holerite.txt" $URL/upload

# Conteúdo em disco ilegível
xxd app/dados/arquivos/teste1/holerite.txt.bin | head -5
grep -c "Holerite" app/dados/arquivos/teste1/holerite.txt.bin   # 0 = o texto não aparece

# Mesmo arquivo enviado de novo: DEK e nonce novos, bytes diferentes no disco
cp app/dados/arquivos/teste1/holerite.txt.bin /tmp/primeiro.bin
curl -s -o /dev/null -b /tmp/sessao.txt --cacert ca/raiz/raiz.crt -F "arquivo=@/tmp/holerite.txt" $URL/upload
cmp /tmp/primeiro.bin app/dados/arquivos/teste1/holerite.txt.bin

# Download íntegro
curl -s -b /tmp/sessao.txt --cacert ca/raiz/raiz.crt $URL/download/holerite.txt

# Altera o último byte e tenta baixar de novo
python3 -c "p='app/dados/arquivos/teste1/holerite.txt.bin'; b=bytearray(open(p,'rb').read()); b[-1]^=1; open(p,'wb').write(b)"
curl -s -w "\nstatus: %{http_code}\n" -b /tmp/sessao.txt --cacert ca/raiz/raiz.crt $URL/download/holerite.txt

# A chave mestra fica no app/.env, fora do Git
git check-ignore -v app/.env
```

## Evidência

Saída de `./scripts/etapas.sh 8`. Os trechos abaixo vêm da saída sem edição; `[...]`
marca linhas omitidas.

```text
$ curl -s -o /dev/null -w "upload: %{http_code}\n" -b $SESSAO --cacert ca/raiz/raiz.crt -F "arquivo=@/tmp/holerite.txt" $URL/upload
upload: 303

$ xxd $BIN | head -5
00000000: ff6d 23f9 f65f 51fa a5dd e877 cc51 727f  .m#.._Q....w.Qr.
00000010: 53e1 8abd c3cb 9598 5337 26cd 6c5e 80a0  S.......S7&.l^..
00000020: a4e2 5b82 ee3b 9fcd 600c ebe5 bb64 a504  ..[..;..`....d..
00000030: fd6a b573 a78d 2e82 880c 0042 a1bd e93d  .j.s.......B...=
00000040: 398a 21a3 2e0c c073 17f3 941c b892 1226  9.!....s.......&

$ grep -c "Holerite" $BIN
0

$ cmp /tmp/primeiro.bin $BIN
/tmp/primeiro.bin app/dados/arquivos/teste1/holerite.txt.bin differ: char 1, line 1

$ curl -s -b $SESSAO --cacert ca/raiz/raiz.crt $URL/download/holerite.txt; echo
Holerite sintetico de teste1: 5000 reais

$ python3 -c "p='app/dados/arquivos/teste1/holerite.txt.bin'; b=bytearray(open(p,'rb').read()); b[-1]^=1; open(p,'wb').write(b)"

$ curl -s -w "\nstatus: %{http_code}\n" -b $SESSAO --cacert ca/raiz/raiz.crt $URL/download/holerite.txt
Arquivo alterado ou corrompido, download bloqueado
status: 500
```

Verificação automática do `etapas.sh`:

```text
== Verificação da etapa 8 ==
  [ok]     conteúdo em disco ilegível
  [ok]     download do arquivo íntegro devolve o original
  [ok]     um byte alterado faz o download falhar
  [ok]     chave mestra fora do Git

Etapa 8 concluída: a verificação passou.
```

## Conclusão

A hipótese se confirmou. O upload respondeu 303, e o `.bin` gravado no disco só tem bytes sem
sentido: o `grep` não achou a palavra "Holerite" (0 ocorrências). Dois envios do mesmo arquivo
geraram arquivos diferentes já no primeiro byte, porque cada upload sorteia uma DEK e nonces novos.

O download do arquivo íntegro devolveu o texto original. Depois de inverter um bit do último byte,
que faz parte da tag do GCM, a app recusou o download com status 500 e não entregou nenhum byte do
conteúdo. A verificação repetiu o teste com outro arquivo e chegou ao mesmo resultado.


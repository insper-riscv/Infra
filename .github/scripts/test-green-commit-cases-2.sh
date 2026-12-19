#!/bin/bash
# Casos 9 a 12 de test-green-commit.sh. Biblioteca: é lida com `source` por
# ele, que cria o diretório tmp e o contador de falhas que ela usa.
declare -g tmp old older ok bad running A B C
# 9. nada passou na janela: um erro
s="$tmp/s9"
new_iter "$s" 1 <<<"$A $old"$'\n'"$C $older"
runs "$s" 1 ci.yml "$A" "$bad"
runs "$s" 1 ci.yml "$C" "$bad"
run_case "nothing green" "$s" FAIL

# 10. uma fila de merge roda o CI em merge_group: o commit não tem execução de
# push e só conta quando o evento está na lista (um commit com push falho e
# merge_group verde também passa)
s="$tmp/s10"
new_iter "$s" 1 <<<"$A $old"$'\n'"$B $older"
mkdir -p "$s/iter1/ci.yml" "$s/iter1/debug.yml"
echo "$ok" >"$s/iter1/ci.yml/$A.merge_group.json"
echo "$ok" >"$s/iter1/debug.yml/$A.merge_group.json"
runs "$s" 1 ci.yml "$B" "$ok"
runs "$s" 1 debug.yml "$B" "$ok"
run_case "merge_group not listed: skipped" "$s" "$B"
run_case "merge_group listed: counts" "$s" "$A" \
  UPSTREAM_EVENTS="push merge_group"
echo "$bad" >"$s/iter1/ci.yml/$A.json"
run_case "failed push, green merge_group, both listed" "$s" "$A" \
  UPSTREAM_EVENTS="push merge_group"

# 11. ACCEPT_COMMAND: só os commits que ele aceita são olhados, os verdes que
# rejeita são pulados (a imagem do Sail volta até um commit que declara a
# versão do Sail que o ACT4 exige), e um comando que não consegue julgar um
# commit (saída 2) é um erro, não uma rejeição. O substituto aceita os commits
# listados no arquivo dado e responde 2 para os de <arquivo>.err.
cat >"$tmp/bin/accept-listed" <<'ACCEPT'
#!/bin/bash
list="$1"; sha="$2"
if grep -qx "$sha" "$list.err" 2> /dev/null; then exit 2; fi
grep -qx "$sha" "$list"
ACCEPT
chmod +x "$tmp/bin/accept-listed"
s="$tmp/s11"
new_iter "$s" 1 <<<"$A $old"$'\n'"$B $older"$'\n'"$C $older"
for x in "$A" "$B" $C; do
  runs "$s" 1 ci.yml "$x" "$ok"
  runs "$s" 1 debug.yml "$x" "$ok"
done
printf '%s\n' "$B" "$C" >"$s/accept"
run_case "accept: newest green rejected, next accepted taken" "$s" "$B" \
  ACCEPT_COMMAND="accept-listed $s/accept"
printf '%s\n' "$C" >"$s/accept"
run_case "accept: walks back over several rejected green commits" "$s" "$C" \
  ACCEPT_COMMAND="accept-listed $s/accept"
: >"$s/accept"
run_case "accept: no green commit accepted, an error" "$s" FAIL \
  ACCEPT_COMMAND="accept-listed $s/accept"
printf '%s\n' "$B" >"$s/accept"
printf '%s\n' "$A" >"$s/accept.err"
run_case "accept: a command that cannot judge stops the choice" "$s" FAIL \
  ACCEPT_COMMAND="accept-listed $s/accept"
rm "$s/accept.err"

# 12. um commit rejeitado que ainda roda não é esperado: não seria escolhido
s="$tmp/s12"
new_iter "$s" 1 <<<"$A $old"$'\n'"$B $older"
new_iter "$s" 2 <<<"$A $old"$'\n'"$B $older"
runs "$s" 1 ci.yml "$A" "$running"
runs "$s" 1 debug.yml "$A" "$running"
runs "$s" 1 ci.yml "$B" "$ok"
runs "$s" 1 debug.yml "$B" "$ok"
runs "$s" 2 ci.yml "$A" "$ok"
runs "$s" 2 debug.yml "$A" "$ok"
runs "$s" 2 ci.yml "$B" "$ok"
runs "$s" 2 debug.yml "$B" "$ok"
printf '%s\n' "$B" >"$s/accept"
run_case "accept: a rejected running commit is not waited for" "$s" "$B" \
  WAIT_MINUTES=5 ACCEPT_COMMAND="accept-listed $s/accept"
if [[ "$(cat "$s/polls")" != 1 ]]; then
  echo "WRONG accept: polled $(cat "$s/polls") times, wanted 1"
  mark_failed
fi

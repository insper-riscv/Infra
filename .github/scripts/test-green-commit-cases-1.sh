#!/bin/bash
# Casos 1 a 8 de test-green-commit.sh. Biblioteca: é lida com `source` por ele,
# que cria o diretório tmp e o contador de falhas que ela usa.

declare -g tmp ok bad running A B
old="$(now '-5 hours')"
older="$(now '-9 hours')"
fresh="$(now '-2 minutes')"

# 1. o commit mais novo passou: é ele
s="$tmp/s1"
new_iter "$s" 1 <<<"$A $old"$'\n'"$B $older"
runs "$s" 1 ci.yml "$A" "$ok"
runs "$s" 1 debug.yml "$A" "$ok"
runs "$s" 1 ci.yml "$B" "$ok"
runs "$s" 1 debug.yml "$B" "$ok"
run_case "newest green" "$s" "$A"

# 2. o mais novo falhou num workflow: fica o anterior
s="$tmp/s2"
new_iter "$s" 1 <<<"$A $old"$'\n'"$B $older"
runs "$s" 1 ci.yml "$A" "$ok"
runs "$s" 1 debug.yml "$A" "$bad"
runs "$s" 1 ci.yml "$B" "$ok"
runs "$s" 1 debug.yml "$B" "$ok"
run_case "newest failed, previous taken" "$s" "$B"

# 3. o mais novo roda e passa na próxima consulta: espera por ele
s="$tmp/s3"
new_iter "$s" 1 <<<"$A $old"$'\n'"$B $older"
new_iter "$s" 2 <<<"$A $old"$'\n'"$B $older"
runs "$s" 1 ci.yml "$A" "$ok"
runs "$s" 1 debug.yml "$A" "$running"
runs "$s" 1 ci.yml "$B" "$ok"
runs "$s" 1 debug.yml "$B" "$ok"
runs "$s" 2 ci.yml "$A" "$ok"
runs "$s" 2 debug.yml "$A" "$ok"
runs "$s" 2 ci.yml "$B" "$ok"
runs "$s" 2 debug.yml "$B" "$ok"
run_case "running, then green: waits" "$s" "$A" WAIT_MINUTES=5

# 4. o mais novo roda e falha: fica o anterior
s="$tmp/s4"
new_iter "$s" 1 <<<"$A $old"$'\n'"$B $older"
new_iter "$s" 2 <<<"$A $old"$'\n'"$B $older"
runs "$s" 1 ci.yml "$A" "$ok"
runs "$s" 1 debug.yml "$A" "$running"
runs "$s" 1 ci.yml "$B" "$ok"
runs "$s" 1 debug.yml "$B" "$ok"
runs "$s" 2 ci.yml "$A" "$ok"
runs "$s" 2 debug.yml "$A" "$bad"
runs "$s" 2 ci.yml "$B" "$ok"
runs "$s" 2 debug.yml "$B" "$ok"
run_case "running, then failed: previous" "$s" "$B" WAIT_MINUTES=5

# 5. o mais novo nunca acaba e a espera esgota: fica o anterior que passou
s="$tmp/s5"
new_iter "$s" 1 <<<"$A $old"$'\n'"$B $older"
runs "$s" 1 ci.yml "$A" "$ok"
runs "$s" 1 debug.yml "$A" "$running"
runs "$s" 1 ci.yml "$B" "$ok"
runs "$s" 1 debug.yml "$B" "$ok"
run_case "wait over: previous green" "$s" "$B" WAIT_MINUTES=0

# 6. uma nova execução que passou depois de uma falha conta
s="$tmp/s6"
new_iter "$s" 1 <<<"$A $old"
runs "$s" 1 ci.yml "$A" "$ok"
runs "$s" 1 debug.yml "$A" "[${bad:1:-1},${ok:1:-1}]"
run_case "re-run that succeeded" "$s" "$A"

# 7. um commit sem execução de um workflow é pulado se antigo, e esperado se
# acabou de ser enviado
s="$tmp/s7"
new_iter "$s" 1 <<<"$A $old"$'\n'"$B $older"
runs "$s" 1 ci.yml "$A" "$ok"
runs "$s" 1 ci.yml "$B" "$ok"
runs "$s" 1 debug.yml "$B" "$ok"
run_case "no run on an old commit: skipped" "$s" "$B"
s="$tmp/s8"
new_iter "$s" 1 <<<"$A $fresh"$'\n'"$B $older"
new_iter "$s" 2 <<<"$A $fresh"$'\n'"$B $older"
runs "$s" 1 ci.yml "$B" "$ok"
runs "$s" 1 debug.yml "$B" "$ok"
runs "$s" 2 ci.yml "$A" "$ok"
runs "$s" 2 debug.yml "$A" "$ok"
runs "$s" 2 ci.yml "$B" "$ok"
runs "$s" 2 debug.yml "$B" "$ok"
run_case "no run yet on a commit pushed a moment ago: waits" "$s" "$A" \
  WAIT_MINUTES=5

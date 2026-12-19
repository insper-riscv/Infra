#!/bin/bash
# O gh de mentira e os auxiliares dos casos. Biblioteca: é lida com `source`
# por test-green-commit.sh, que cria o diretório tmp que ela usa.

declare -g tmp script
export ok='[{"s":"completed","c":"success"}]'
export bad='[{"s":"completed","c":"failure"}]'
export running='[{"s":"in_progress","c":null}]'
export A=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
export B=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
export C=cccccccccccccccccccccccccccccccccccccccc
mkdir "$tmp/bin"

# Um substituto de `gh api`: a lista de commits vem de
# <cenário>/iter<N>/commits e as execuções de um workflow num commit de
# <cenário>/iter<N>/<workflow>/<sha>.json. N conta as consultas da lista, e a
# última iteração se repete, então um cenário descreve uma execução que acaba
# depois.
cat >"$tmp/bin/gh" <<'GH'
#!/bin/bash
url="$2"
n=$(cat "$SCENARIO/polls" 2> /dev/null || echo 0)
case "$url" in
  repos/*/commits\?*)
    n=$((n + 1)); echo "$n" > "$SCENARIO/polls"
    d="$SCENARIO/iter$n"
    [[ -d "$d" ]] || d="$SCENARIO/iter$(ls "$SCENARIO" | grep -c '^iter')"
    echo "$d" > "$SCENARIO/dir"; cat "$d/commits" ;;
  repos/*/actions/workflows/*/runs\?*)
    wf="${url#*workflows/}"; wf="${wf%%/*}"
    sha="${url#*head_sha=}"; sha="${sha%%&*}"
    ev="${url#*event=}"; ev="${ev%%&*}"; ext=json
    [[ "$ev" = push ]] || ext="$ev.json"
    f="$(cat "$SCENARIO/dir")/$wf/$sha.$ext"
    if [[ -f "$f" ]]; then cat "$f"; else echo '[]'; fi ;;
  *) echo "unexpected $url" >&2; exit 1 ;;
esac
GH
chmod +x "$tmp/bin/gh"

now() { date -u -d "$1" +%Y-%m-%dT%H:%M:%SZ; }
fail=0

# new_iter <cenário> <n>: os commits (do mais novo ao mais antigo) vêm como
# linhas "sha data" no stdin
new_iter() {
  mkdir -p "$1/iter$2"
  cat >"$1/iter$2/commits"
}
# runs <cenário> <n> <workflow> <sha> <json>
runs() {
  mkdir -p "$1/iter$2/$3"
  echo "$5" >"$1/iter$2/$3/$4.json"
}
export fail
# Marca a execução como falha, para os casos que não estão neste arquivo.
mark_failed() { fail=1; }

# run_case <nome> <cenário> <sha esperado ou FAIL> [env...]
run_case() {
  local name="$1" scen="$2" want="$3" out rc=0
  shift 3
  # Os ajustes do script que o ambiente do job já define (UPSTREAM_EVENTS no
  # Sail image, por exemplo) são tirados, para cada caso valer com os padrões e
  # só com o que ele mesmo passa.
  out=$(env -u UPSTREAM_BRANCH -u UPSTREAM_EVENTS -u WAIT_MINUTES -u DEPTH \
    -u ACCEPT_COMMAND PATH="$tmp/bin:$PATH" SCENARIO="$scen" POLL_SECONDS=0 \
    SETTLE_MINUTES=10 UPSTREAM_REPO="owner/repo" \
    REQUIRED_WORKFLOWS="ci.yml debug.yml" "$@" bash "$script" \
    2>"$scen/stderr") || rc=$?
  if [[ "$want" = FAIL ]]; then
    if ((rc != 0)); then echo "ok    $name"; else
      echo "WRONG $name: wanted a failure, got $out"
      fail=1
    fi
  elif ((rc == 0)) && [[ "$out" = "$want" ]]; then
    echo "ok    $name"
  else
    echo "WRONG $name: wanted $want, got '$out' (exit $rc)"
    sed 's/^/        /' "$scen/stderr"
    fail=1
  fi
}

#!/bin/bash
# Casos de test-sail-version.sh que escolhem um commit (act4_green_commit e o
# passo a passo da imagem do Sail). Biblioteca: é lida com `source` por ele, que
# define here e lib.

declare -g here lib

# walk <versão>: o que green-commit.sh escolhe, ou FAIL
walk() {
  UPSTREAM_REPO=o/sail REQUIRED_WORKFLOWS=ci.yml WAIT_MINUTES=0 \
    POLL_SECONDS=0 ACCEPT_COMMAND="bash $lib sail_release_is o/sail $1" \
    bash "$here/green-commit.sh" 2>/dev/null || echo FAIL
}

test_choice() {
  local now url
  # 3. act4_green_commit segue o ramo act4 de riscv/riscv-arch-test e o
  # regress.yml dele
  now="$(date -u -d '-5 hours' +%Y-%m-%dT%H:%M:%SZ)"
  echo "$A $now" >"$COMMITS"
  : >"$LOG"
  check "act4_green_commit prints the green commit" "$A" \
    "$(act4_green_commit 2>/dev/null)"
  url='^repos/riscv/riscv-arch-test'
  check "act4_green_commit asks for the act4 branch" 1 \
    "$(grep -c "$url/commits?sha=act4&" "$LOG")"
  url+="/actions/workflows/regress.yml/runs"
  check "act4_green_commit asks for regress.yml on push" 1 \
    "$(grep -c "$url?head_sha=$A&event=push&" "$LOG")"

  # 4. o passo a passo da imagem do Sail: o commit verde mais novo que declara
  # a versão que o ACT4 exige
  printf '%s %s\n' "$A" "$now" "$B" "$now" "$C" "$now" >"$COMMITS"
  check "walk: the newest declares the version" "$A" "$(walk 0.17)"
  check "walk: back to an older commit" "$B" "$(walk 0.16)"
  check "walk: no commit declares it, a failure" FAIL "$(walk 0.15)"
  rm "$RAW/o/sail/$A/cmake/project_version.cmake"
  check "walk: a commit whose version cannot be read stops it" FAIL \
    "$(walk 0.16)"
}

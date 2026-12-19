#!/bin/bash
# O curl e o gh de mentira e os auxiliares de test-sail-version.sh. Biblioteca:
# é lida com `source` por ele, que cria o diretório tmp que ela usa.

declare -g tmp
export A=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
export B=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
export C=cccccccccccccccccccccccccccccccccccccccc
mkdir -p "$tmp/bin" "$tmp/raw"

# Um substituto de `curl -fsSL <url>`: https://raw.githubusercontent.com/<path>
# vem de $tmp/raw/<path>, e um arquivo ausente é um download falho, como o
# curl -f dá num 404.
cat >"$tmp/bin/curl" <<'CURL'
#!/bin/bash
for url in "$@"; do :; done
f="$RAW/${url#https://raw.githubusercontent.com/}"
if [[ -f "$f" ]]; then cat "$f"; else exit 22; fi
CURL
# Um substituto de `gh api`: os commits de todo ramo estão em $tmp/commits e
# toda execução de todo workflow passou; as URLs pedidas vão para $tmp/gh.log.
cat >"$tmp/bin/gh" <<'GH'
#!/bin/bash
echo "$2" >> "$LOG"
case "$2" in
  repos/*/commits\?*) cat "$COMMITS" ;;
  repos/*/actions/workflows/*/runs\?*)
    echo '[{"s":"completed","c":"success"}]' ;;
  *) echo "unexpected $2" >&2; exit 1 ;;
esac
GH
chmod +x "$tmp/bin/curl" "$tmp/bin/gh"
export PATH="$tmp/bin:$PATH" RAW="$tmp/raw" LOG="$tmp/gh.log"
export COMMITS="$tmp/commits"

fail=0
export fail
# check <nome> <esperado> <obtido>
check() {
  if [[ "$2" = "$3" ]]; then echo "ok    $1"; else
    echo "WRONG $1: wanted '$2', got '$3'"
    fail=1
  fi
}
# sail_cmake <repo> <sha> <versão>: o cmake/project_version.cmake de um commit
# do sail-riscv
sail_cmake() {
  mkdir -p "$RAW/$1/$2/cmake"
  printf 'set(sail_riscv_version_major 0)\nset(%s "%s")\n' \
    sail_riscv_release_version "$3" >"$RAW/$1/$2/cmake/project_version.cmake"
}
# act4_config <sha> <linha>: o framework/src/act/config.py de um commit do ACT4
act4_config() {
  local dir="$RAW/riscv/riscv-arch-test/$1/framework/src/act"
  mkdir -p "$dir"
  printf 'import os\n%s\nOTHER = "x"\n' "$2" >"$dir/config.py"
}

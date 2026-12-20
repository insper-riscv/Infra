#!/bin/bash
# Os wrappers de compilador e de ferramentas que scripts/cxx-libs.sh entrega ao
# configure e ao make do GCC. Biblioteca: é lida com `source` por aquele script
# e não roda sozinha. Usa as globais work (diretório temporário), tool (prefixo
# das ferramentas do alvo), prefix e tuple.
declare -g work tool prefix tuple

# O configure e o build perguntam ao compilador quais são as variantes
# (-print-multi-lib). Estes wrappers respondem só com as linhas do lote em
# construção, que é como um lote é escolhido. Com CXX_SYNTH_LINE definida (uma
# linha <diretório>;@march=...@mabi=... que o GCC não lista), respondem só
# com essa linha, que é como scripts/libs-build.sh gera uma variante fora da
# lista do GCC.
write_compiler_wrappers() {
  local lang
  mkdir "$work/wrap"
  for lang in gcc g++; do
    cat >"$work/wrap/wrap-$lang" <<WRAP
#!/bin/bash
for arg in "\$@"; do
  case "\$arg" in
    -print-multi-lib|--print-multi-lib)
      if [[ -n "\${CXX_SYNTH_LINE:-}" ]]; then
        echo "\$CXX_SYNTH_LINE"
      else
        $tool-$lang "\$@" | grep -Fx -f "\$CXX_BATCH_LINES"
      fi
      exit ;;
  esac
done
# LIBS_GCC_B é a libgcc gerada por scripts/libs-build.sh, na frente da do GCC.
# Com LIBS_THREADS=posix (libs-build --threads posix) o GCC, construído sem
# threads, se diz posix (o configure da libstdc++ lê o -v) e acha o pthread.h. O
# _GLIBCXX_USE_SCHED_YIELD faz o yield() da biblioteca chamar o sched_yield.
if [[ "\${LIBS_THREADS:-single}" = posix ]]; then
  for arg in "\$@"; do
    if [[ "\$arg" = -v ]]; then
      $tool-$lang "\$@" 2>&1 \
      | sed "s/^Thread model: single/Thread model: posix/" >&2
      exit "\${PIPESTATUS[0]}"
    fi
  done
  exec $tool-$lang \${LIBS_GCC_B:+"-B\$LIBS_GCC_B/"} \\
    -isystem "\$LIBS_PTHREAD_INCLUDE" \\
    \${LIBS_GTHR_DIR:+-isystem "\$LIBS_GTHR_DIR"} \\
    -D_GLIBCXX_GTHREAD_USE_WEAK=0 -D_GLIBCXX_USE_SCHED_YIELD=1 "\$@"
fi
exec $tool-$lang \${LIBS_GCC_B:+"-B\$LIBS_GCC_B/"} "\$@"
WRAP
    chmod +x "$work/wrap/wrap-$lang"
  done
}

# Os arquivos .a são tornados determinísticos: ar e ranlib rodam no modo D
# (sem data, dono nem modo de arquivo no .a), então os mesmos objetos dão o
# mesmo libstdc++.a, libstdc++exp.a e libsupc++.a em qualquer máquina e em
# qualquer dia. O libtool chama $AR com flags próprias (cru), então o wrapper
# acrescenta D às letras de operação em vez de depender de AR_FLAGS.
write_archive_wrappers() {
  cat >"$work/wrap/wrap-ar" <<WRAP
#!/bin/bash
# o libtool chama: ar --plugin <plugin lto> cru <arquivo> <objetos>; o D vai
# nas letras de operação.
args=()
done=0
for arg in "\$@"; do
  if [[ "\$done" = 0 && "\$arg" =~ ^-?[a-zA-Z]+\$ && "\$arg" != -[Vh] ]]; then
    arg="\${arg}D"; done=1
  fi
  args+=("\$arg")
done
exec $tool-ar "\${args[@]}"
WRAP
  cat >"$work/wrap/wrap-ranlib" <<WRAP
#!/bin/bash
exec $tool-ranlib -D "\$@"
WRAP
  chmod +x "$work/wrap/wrap-ar" "$work/wrap/wrap-ranlib"
}

# O configure das bibliotecas do alvo pega ar e ranlib do diretório de
# ferramentas de build e os grava no libtool, então a variável AR_FOR_TARGET
# sozinha não chega aos arquivos .a. Uma cópia desse diretório (links) com os
# dois wrappers no lugar de ar e ranlib é o que o configure recebe.
link_build_tools() {
  local f
  mkdir "$work/btt"
  for f in "$prefix/$tuple/bin"/*; do
    ln -s "$f" "$work/btt/$(basename "$f")"
  done
  ln -sf "$work/wrap/wrap-ar" "$work/btt/ar"
  ln -sf "$work/wrap/wrap-ranlib" "$work/btt/ranlib"
}

# Escreve todos os wrappers em $work/wrap e o diretório $work/btt.
write_wrappers() {
  write_compiler_wrappers
  write_archive_wrappers
  link_build_tools
}

#!/usr/bin/env bash
# Escreve hello.c e hello.cpp, os programas que o smoke.sh compila e liga, na pasta dada: um programa C que
# usa a libm e um C++ com contêiner e exceção.
#
#   docker/base/glibc/programs.sh <pasta>
set -euo pipefail

dir="${1:?uso: programs.sh <pasta>}"

cat >"$dir/hello.c" <<'C'
#include <math.h>
#include <stdio.h>
#include <string.h>

int main(int argc, char** argv) {
  char buf[32];
  strncpy(buf, argc > 1 ? argv[1] : "glibc", sizeof buf - 1);
  buf[sizeof buf - 1] = '\0';
  printf("%s %f\n", buf, sqrt((double)argc));
  return 0;
}
C

cat >"$dir/hello.cpp" <<'CPP'
#include <iostream>
#include <map>
#include <stdexcept>
#include <string>
#include <vector>

int main() {
  std::vector<int> v{3, 1, 2};
  std::map<std::string, int> m{{"a", 1}, {"b", 2}};
  try {
    if (v.at(1) == 1) {
      throw std::runtime_error("boom");
    }
  } catch (const std::exception& e) {
    std::cout << e.what() << ' ' << m["b"] << std::endl;
  }
  return 0;
}
CPP

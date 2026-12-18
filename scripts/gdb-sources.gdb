# Os fontes das bibliotecas instalados na ci-elf, para o GDB listar o código de
# funções da picolibc, da libstdc++ e da libgcc. Cada par é o caminho gravado
# na informação de depuração e onde o fonte está. A ci-elf carrega este arquivo
# em todo GDB que abre.
set substitute-path /build/out/../../src /opt/riscv-foundation/riscv32-elf/libs-src/picolibc
set substitute-path ../../src /opt/riscv-foundation/riscv32-elf/libs-src/picolibc
set substitute-path /gcc-src/gcc /opt/riscv-foundation/riscv32-elf/libs-src/gcc
set substitute-path /src/gcc /opt/riscv-foundation/riscv32-elf/libs-src/gcc

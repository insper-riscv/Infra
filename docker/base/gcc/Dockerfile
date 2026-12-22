# O GCC RISC-V para toda combinação das bases I e E, multiplicação (nenhuma, Zmmul, M), F e D com
# os ABIs que cada uma permite, e sem ou com A, C e B, para RV32 e para RV64 (384 variantes, 192 de cada
# largura, D só com a base I), sozinho:
# binutils, o compilador, a libgcc, o GDB (com Python e Guile) e o OpenOCD, sem biblioteca C. A base-picolibc é compilada
# com este compilador e acrescentada ao mesmo prefixo. Veja docs/pt-br/docker/base-gcc.md.
#
#   docker build -f docker/base/gcc/Dockerfile -t base-gcc \
#     --build-arg RISCV_GNU_TOOLCHAIN_COMMIT="$(git ls-remote https://github.com/riscv-collab/riscv-gnu-toolchain HEAD | cut -f1)" \
#     --build-arg PYTHON_VERSION="$(sed -n 's/^ARG PYTHON_VERSION=//p' docker/ci/vhdl/Dockerfile)" \
#     --build-arg OPENOCD_COMMIT="$(git ls-remote https://github.com/openocd-org/openocd refs/heads/master | cut -f1)" .

ARG BASE_IMAGE=ubuntu:26.04
# A imagem oficial do uv (multi-arquitetura, binário estático), de onde o estágio de build copia o uv que
# instala o Python embutido no GDB.
ARG UV_IMAGE=ghcr.io/astral-sh/uv:latest

FROM ${UV_IMAGE} AS uv

FROM ${BASE_IMAGE} AS build
ARG RISCV_GNU_TOOLCHAIN_COMMIT
# A release a que o commit pertence (uma release com nome de data, 2026.10.29, dá a data da linha 2 do .tag).
ARG RISCV_GNU_TOOLCHAIN_RELEASE=
# A versão do GCC que o commit traz (com -dev quando o gcc dele não é uma release): a primeira palavra da linha 2 do .tag.
# Vazia num build local, que então lê o BASE-VER do gcc que constrói.
ARG RISCV_GNU_TOOLCHAIN_GCC_VERSION=
# A versão do GDB que o commit traz (o version.in do submódulo gdb), a mesma que o .tag grava; vai no rótulo
# riscv-gnu-toolchain.gdb. Vazia num build local, que então deixa o rótulo vazio.
ARG RISCV_GNU_TOOLCHAIN_GDB_VERSION=
# O Python embutido no GDB: a série (3.14) ou a versão completa (3.14.10) que o uv instala, a mesma da ci-vhdl
# (o ARG PYTHON_VERSION de docker/ci/vhdl/Dockerfile, que o workflow resolve para a versão completa). Vai no
# rótulo gdb.python.
ARG PYTHON_VERSION
# A versão do uv da imagem UV_IMAGE, para o rótulo gdb.uv; quando dada, o build falha se o uv copiado é outro.
ARG UV_VERSION=
# A série do Guile embutido no GDB (o pacote guile-<série>-dev do Ubuntu); as imagens que levam o GDB
# instalam o runtime guile-<série>-libs da mesma série.
ARG GUILE_SERIES=3.0
# A versão completa do Guile, para o rótulo gdb.guile; quando dada, o build falha se o Guile ligado é outro.
ARG GUILE_VERSION=

RUN test -n "${RISCV_GNU_TOOLCHAIN_COMMIT}" \
 || { echo "pass --build-arg RISCV_GNU_TOOLCHAIN_COMMIT=<commit>"; exit 1; }
RUN test -n "${PYTHON_VERSION}" \
 || { echo "pass --build-arg PYTHON_VERSION=<the ARG PYTHON_VERSION of docker/ci/vhdl/Dockerfile>"; exit 1; }

# libncurses-dev é só do GDB (a biblioteca de terminal da linha de comando e da interface de texto), e
# guile-<série>-dev e pkg-config também (o Guile embutido, que o configure do GDB acha pelo pkg-config).
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      autoconf automake autotools-dev curl python3 \
      libmpc-dev libmpfr-dev libgmp-dev gawk build-essential bison flex texinfo \
      gperf libtool patchutils bc zlib1g-dev libexpat1-dev git ca-certificates \
      libncurses-dev "guile-${GUILE_SERIES}-dev" pkg-config \
 && rm -rf /var/lib/apt/lists/*

RUN git init /src \
 && git -C /src fetch --depth 1 https://github.com/riscv-collab/riscv-gnu-toolchain "${RISCV_GNU_TOOLCHAIN_COMMIT}" \
 && git -C /src checkout FETCH_HEAD \
 && git -C /src submodule update --init --depth 1 binutils gcc gdb

# As rotinas save-restore da libgcc (-msave-restore) salvam de s2 a s11 no ramo de 64 bits até para
# a base E, que não tem esses registradores, então a libgcc de rv64e/lp64e não monta. O patch dá a
# esse ramo o tratamento que o de 32 bits tem (rotinas de 0 a 2, com ra, s0 e s1). Se ele deixar de
# aplicar, o GCC mudou esse arquivo: confira se o defeito foi corrigido e remova o patch.
COPY docker/base/gcc/patches/riscv-rv64e-save-restore.patch /tmp/riscv-rv64e-save-restore.patch
RUN git -C /src/gcc apply --check /tmp/riscv-rv64e-save-restore.patch \
 || { echo "docker/base/gcc/patches/riscv-rv64e-save-restore.patch no longer applies to libgcc/config/riscv/save-restore.S: GCC changed that file, check if it already supports RV64E and remove the patch"; exit 1; } \
 && git -C /src/gcc apply /tmp/riscv-rv64e-save-restore.patch \
 && rm /tmp/riscv-rv64e-save-restore.patch

# O Python do uv que o GDB embute, em /opt/uv/python como na ci-vhdl: o mesmo caminho, então a biblioteca
# libpython que o GDB liga é a que a ci-elf herda da ci-vhdl. Ele fica só neste estágio.
COPY --from=uv /uv /uvx /usr/local/bin/
ENV UV_PYTHON_INSTALL_DIR=/opt/uv/python \
    UV_PYTHON_PREFERENCE=only-managed
RUN uv python install "${PYTHON_VERSION}"

# binutils e GDB do riscv-gnu-toolchain, depois o compilador configurado aqui (a regra de picolibc dele
# desliga o multilib): front ends C e C++, instalados, e a libgcc construída com ele para cada variante.
# O GDB é construído com o Python do uv e o Guile do Ubuntu embutidos (bibliotecas compartilhadas) e
# com a libexpat estática (as descrições de alvo em XML), e instala também o simulador RISC-V
# (riscv32-unknown-elf-run), o gdb-add-index e o gstack. O diretório de bibliotecas do Python que ele grava (dele
# sai o nome de programa com que a libpython acha a biblioteca padrão) e o rpath da libpython são os do diretório da série
# que o uv mantém (cpython-3.14-linux-<arquitetura>-gnu, um link para a versão instalada), então uma
# versão nova da mesma série na ci-vhdl não exige reconstruir o GDB; uma série nova exige.
# Os programas do host têm os símbolos removidos, que são a maior parte do tamanho da instalação. As
# variantes são listadas por scripts/gcc-multilib.sh, sendo rv32i/ilp32 a padrão (modelo de código medlow;
# as variantes RV64, lp64*, recebem medany, o modelo de que precisam acima de 2 GiB); o argumento de build
# MULTILIB substitui essa lista, no formato de --with-multilib-generator. O riscv-gnu-toolchain é
# configurado em /build e o compilador em /build/gcc.
COPY scripts/gcc-multilib.sh scripts/gcc_multilib.py /usr/local/bin/
ARG MULTILIB=""
# bash com pipefail daqui em diante: um comando que falha no meio de um pipe falha o RUN.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
WORKDIR /build
RUN multilib="${MULTILIB:-$(bash /usr/local/bin/gcc-multilib.sh)}" \
 && prefix=/opt/riscv-foundation/riscv32-elf \
 && python="$(uv python find "${PYTHON_VERSION}")" \
 && python_series="$("$python" -c 'import sys; print("%d.%d" % sys.version_info[:2])')" \
 && python_dir="$(find /opt/uv/python -mindepth 1 -maxdepth 1 -type l -name "cpython-${python_series}-linux-*-gnu")" \
 && test -x "$python_dir/bin/python3" \
 && /src/configure --prefix="$prefix" --with-arch=rv32i --with-abi=ilp32 --enable-picolibc \
 && make -j"$(nproc)" stamps/build-binutils-picolibc \
 && make -j"$(nproc)" stamps/build-gdb-picolibc \
      GDB_TARGET_FLAGS_EXTRA="--with-python=$python_dir/bin/python3 --with-python-libdir=$python_dir/lib --with-guile=guile-${GUILE_SERIES} --with-libexpat-type=static LDFLAGS=-Wl,-L$python_dir/lib,-rpath,$python_dir/lib" \
 && mkdir /build/gcc \
 && env -C /build/gcc /src/gcc/configure --target=riscv32-unknown-elf --prefix="$prefix" \
      --disable-shared --disable-threads --with-system-zlib --enable-tls --with-newlib --with-picolibc \
      --with-sysroot="$prefix/riscv32-unknown-elf" \
      --disable-libmudflap --disable-libssp --disable-libquadmath --disable-libgomp --disable-nls \
      --disable-tm-clone-registry --src=/src/gcc \
      --with-multilib-generator="${multilib}" \
      --with-arch=rv32i --with-abi=ilp32 --with-isa-spec=20191213 --enable-languages=c,c++ \
      --with-specs='%{mabi=lp64*:%{!mcmodel=*:-mcmodel=medany}}' \
      CFLAGS_FOR_TARGET="-Os" CXXFLAGS_FOR_TARGET="-Os" \
 && make -C /build/gcc -j"$(nproc)" all-gcc \
 && make -C /build/gcc install-gcc \
 && make -C /build/gcc -j"$(nproc)" all-target-libgcc \
 && make -C /build/gcc install-target-libgcc \
 && { echo "${RISCV_GNU_TOOLCHAIN_COMMIT}"; echo "${RISCV_GNU_TOOLCHAIN_GCC_VERSION:-$(cat /src/gcc/gcc/BASE-VER)} $(case "${RISCV_GNU_TOOLCHAIN_RELEASE}" in [0-9][0-9][0-9][0-9].[0-9][0-9].[0-9][0-9]) echo "${RISCV_GNU_TOOLCHAIN_RELEASE}" | tr . - ;; *) git -C /src log -1 --format=%cs ;; esac) ($(echo "${RISCV_GNU_TOOLCHAIN_COMMIT}" | cut -c1-7)), gdb $(cat /src/gdb/gdb/version.in) (python $("$python" -c 'import platform; print(platform.python_version())'), uv $(uv --version | cut -d ' ' -f 2), guile $(pkg-config --modversion "guile-${GUILE_SERIES}")), $(echo "${multilib}" | tr ';' '\n' | wc -l) variants"; } > "$prefix/.tag" \
 && find "$prefix/bin" "$prefix/libexec" "$prefix/riscv32-unknown-elf/bin" -type f -perm /111 \
      -exec bash -c 'for f; do [ "$(head -c 4 "$f" | tail -c 3)" = ELF ] && strip --strip-unneeded "$f"; done; true' bash {} + \
 && rm -rf /build /src
WORKDIR /

# Falha o build, antes de publicar qualquer coisa, se o compilador não roda, não assume rv32i
# com ilp32 como padrão (a raiz do diretório de bibliotecas), ou não tem a libgcc de alguma variante;
# ou se o GDB não roda, não tem o alvo riscv32-unknown-elf com a arquitetura riscv:rv32, não lê um ELF
# rv32im desse compilador, ou não é a versão do .tag e do argumento RISCV_GNU_TOOLCHAIN_GDB_VERSION;
# ou se, num ambiente vazio (env -i, sem PYTHONHOME nem PATH), o Python embutido não roda, não importa
# o módulo gdb ou não é a série de PYTHON_VERSION, o Guile embutido não roda, ou o Python, o uv e o
# Guile não são os do .tag e dos argumentos PYTHON_VERSION, UV_VERSION e GUILE_VERSION.
RUN export PATH="/opt/riscv-foundation/riscv32-elf/bin:${PATH}" \
 && riscv32-unknown-elf-gcc --version \
 && riscv32-unknown-elf-gcc -print-multi-lib \
 && test "$(riscv32-unknown-elf-gcc -print-multi-directory)" = "." \
 && test "$(riscv32-unknown-elf-gcc -print-multi-lib | head -n 1)" = ".;" \
 && test "$(riscv32-unknown-elf-gcc -print-multi-lib | wc -l)" = "$(tail -n 1 /opt/riscv-foundation/riscv32-elf/.tag | sed 's/.*, \([0-9][0-9]*\) variants$/\1/')" \
 && riscv32-unknown-elf-gcc -print-multi-lib | while read -r line; do \
      read -ra v <<< "$(printf '%s' "${line#*;}" | sed 's/@/ -/g')"; \
      test -s "$(riscv32-unknown-elf-gcc "${v[@]}" -print-libgcc-file-name)" || exit 1; \
    done \
 && riscv32-unknown-elf-gdb --version \
 && riscv32-unknown-elf-gdb -batch -ex "show configuration" | grep -F -- "--target=riscv32-unknown-elf" > /dev/null \
 && riscv32-unknown-elf-gdb -batch -ex "set architecture riscv:rv32" | grep -F "\"riscv:rv32\"" > /dev/null \
 && gdb_version="$(riscv32-unknown-elf-gdb --version | sed -n '1s/^GNU gdb ([^)]*) //p')" \
 && tail -n 1 /opt/riscv-foundation/riscv32-elf/.tag | grep -F ", gdb ${gdb_version} (" > /dev/null \
 && { test -z "${RISCV_GNU_TOOLCHAIN_GDB_VERSION}" || test "${RISCV_GNU_TOOLCHAIN_GDB_VERSION}" = "${gdb_version}"; } \
 && gdb=/opt/riscv-foundation/riscv32-elf/bin/riscv32-unknown-elf-gdb \
 && test "$(env -i "$gdb" -batch -ex "python print(1)")" = 1 \
 && env -i "$gdb" -batch -ex "python import gdb; print(gdb.VERSION)" | grep -Fx "${gdb_version}" > /dev/null \
 && gdb_python="$(env -i "$gdb" -batch -ex "python import platform; print(platform.python_version())")" \
 && test "$(echo "${gdb_python}" | cut -d . -f 1,2)" = "$(echo "${PYTHON_VERSION}" | cut -d . -f 1,2)" \
 && { test "$(echo "${PYTHON_VERSION}" | tr -cd . | wc -c)" != 2 || test "${gdb_python}" = "${PYTHON_VERSION}"; } \
 && test "$(env -i "$gdb" -batch -ex "guile (display 1) (force-output)")" = 1 \
 && gdb_guile="$(env -i "$gdb" -batch -ex "guile (display (version)) (force-output)")" \
 && test "$(env -i "$gdb" -batch -ex "guile (display (effective-version)) (force-output)")" = "${GUILE_SERIES}" \
 && { test -z "${GUILE_VERSION}" || test "${gdb_guile}" = "${GUILE_VERSION}"; } \
 && uv_version="$(uv --version | cut -d ' ' -f 2)" \
 && { test -z "${UV_VERSION}" || test "${uv_version}" = "${UV_VERSION}"; } \
 && tail -n 1 /opt/riscv-foundation/riscv32-elf/.tag | grep -F ", gdb ${gdb_version} (python ${gdb_python}, uv ${uv_version}, guile ${gdb_guile}), " > /dev/null \
 && printf 'void _start(void) { for (;;) ; }\n' > /tmp/t.c \
 && riscv32-unknown-elf-gcc -march=rv32im -mabi=ilp32 -nostdlib -g -o /tmp/t.elf /tmp/t.c \
 && riscv32-unknown-elf-gdb -batch -ex "info files" /tmp/t.elf | grep -F "file type elf32-littleriscv" > /dev/null \
 && rm /tmp/t.c /tmp/t.elf


# O OpenOCD oficial (o RISC-V está em src/target/riscv), no mesmo prefixo, com os adaptadores USB Blaster
# (Intel, as duas gerações), FTDI, CMSIS-DAP (HID e USB) e J-Link, e jtag_vpi e remote_bitbang (JTAG por
# TCP, para depurar o processador simulado no GHDL e o Spike); os demais adaptadores que essas
# bibliotecas permitem entram também. OPENOCD_COMMIT é obrigatório, e OPENOCD_VERSION, quando dado, é
# conferido contra a versão que o OpenOCD construído imprime.
FROM ${BASE_IMAGE} AS openocd
ARG OPENOCD_COMMIT
ARG OPENOCD_VERSION=
RUN test -n "${OPENOCD_COMMIT}" \
 || { echo "pass --build-arg OPENOCD_COMMIT=<commit of https://github.com/openocd-org/openocd>"; exit 1; }

# As bibliotecas dos adaptadores (libusb, libftdi1, hidapi e libjaylink) e o interpretador Tcl (jimtcl).
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      build-essential autoconf automake libtool pkg-config texinfo git ca-certificates \
      libusb-1.0-0-dev libftdi1-dev libhidapi-dev libjaylink-dev libjim-dev \
 && rm -rf /var/lib/apt/lists/*

RUN git init /src \
 && git -C /src fetch --depth 1 https://github.com/openocd-org/openocd "${OPENOCD_COMMIT}" \
 && git -C /src checkout FETCH_HEAD

# O jimtcl é ligado estaticamente (sem o link libjim.so o ligador usa a libjim.a), então as imagens finais
# não precisam do pacote dele, cujo nome muda com a versão; as bibliotecas que ele usa (libssl, libcrypto e
# zlib) são as da imagem base. As outras bibliotecas ficam compartilhadas, e as imagens que levam o
# OpenOCD instalam os pacotes delas. O .openocd.tag tem o commit e a versão que o OpenOCD imprime.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
WORKDIR /build
RUN prefix=/opt/riscv-foundation/riscv32-elf \
 && rm "/usr/lib/$(gcc -dumpmachine)/libjim.so" \
 && env -C /src ./bootstrap nosubmodule \
 && /src/configure --prefix="$prefix" --disable-werror --disable-doxygen-html \
      --enable-ftdi --enable-usb-blaster --enable-usb-blaster-2 --enable-cmsis-dap --enable-cmsis-dap-v2 \
      --enable-jlink --enable-jtag_vpi --enable-remote-bitbang \
      LIBS="-l:libssl.so.3 -l:libcrypto.so.3 -l:libz.so.1 -l:libm.so.6" \
 && make -j"$(nproc)" \
 && make install \
 && strip --strip-unneeded "$prefix/bin/openocd" \
 && { echo "${OPENOCD_COMMIT}"; "$prefix/bin/openocd" --version 2>&1 | head -n 1; } > "$prefix/.openocd.tag" \
 && rm -rf /build /src "$prefix/share/info" "$prefix/share/man"
WORKDIR /

# Falha o build se o OpenOCD não roda, não liga a libjim estaticamente, não é o commit e a versão dados
# ou não tem o alvo riscv e os adaptadores pedidos.
RUN openocd=/opt/riscv-foundation/riscv32-elf/bin/openocd \
 && ! ldd "$openocd" | grep -E "libjim|not found" \
 && version="$(tail -n 1 /opt/riscv-foundation/riscv32-elf/.openocd.tag)" \
 && echo "$version" | grep -F "$(echo "${OPENOCD_COMMIT}" | cut -c1-7)" > /dev/null \
 && { test -z "${OPENOCD_VERSION}" || echo "$version" | grep -F "Open On-Chip Debugger ${OPENOCD_VERSION}-" > /dev/null; } \
 && adapters="$("$openocd" -c 'adapter list' -c shutdown 2>&1)" \
 && for a in ftdi usb_blaster jtag_vpi remote_bitbang cmsis-dap jlink; do \
      grep -qw -- "$a" <<< "$adapters" || { echo "OpenOCD has no $a adapter"; exit 1; }; \
    done \
 && grep -qw riscv <<< "$("$openocd" -c 'target types' -c shutdown 2>&1)"

FROM scratch
ARG RISCV_GNU_TOOLCHAIN_COMMIT
ARG RISCV_GNU_TOOLCHAIN_GDB_VERSION=
ARG PYTHON_VERSION
ARG UV_VERSION=
ARG GUILE_VERSION=
ARG OPENOCD_COMMIT
ARG OPENOCD_VERSION=
LABEL riscv-gnu-toolchain.commit="${RISCV_GNU_TOOLCHAIN_COMMIT}" \
      riscv-gnu-toolchain.gdb="${RISCV_GNU_TOOLCHAIN_GDB_VERSION}" \
      gdb.python="${PYTHON_VERSION}" \
      gdb.uv="${UV_VERSION}" \
      gdb.guile="${GUILE_VERSION}" \
      openocd.commit="${OPENOCD_COMMIT}" \
      openocd.version="${OPENOCD_VERSION}"
COPY --from=build /opt/riscv-foundation/riscv32-elf /opt/riscv-foundation/riscv32-elf
COPY --from=openocd /opt/riscv-foundation/riscv32-elf /opt/riscv-foundation/riscv32-elf

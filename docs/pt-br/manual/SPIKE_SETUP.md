# Compilando o Spike

O build do Spike (`riscv-software-src/riscv-isa-sim`) gera estes binários e
bibliotecas:

| Componente | Papel |
| :--- | :--- |
| `spike` | O simulador de referência RISC-V em si: executa um binário compilado e reporta o estado da memória/registradores |
| `spike-debug` | O `spike` com o módulo de debug no endereço `0x0`, usado pela suíte de debug do `riscv-tests` |
| `spike-dasm` | Desmonta trechos de código de máquina RISC-V em assembly |
| `elf2hex` | Converte um binário ELF num arquivo hex, formato usado por memórias de inicialização de FPGA (BRAM) |
| `xspike` | Front-end gráfico (X11) do Spike |
| `termios-xspike` | Variante do `xspike` para terminal serial |
| `spike-log-parser` | Interpreta o log de execução que o Spike produz |
| `libfesvr` | Biblioteca do "front-end server": carrega o ELF, implementa as syscalls que o binário simulado chama |
| `libriscv` | Biblioteca central da simulação: decodifica e executa as instruções RISC-V |
| `libdisasm` | Biblioteca de desmontagem usada pelo `spike-dasm` e pelo Spike em si |
| `libsoftfloat` | Biblioteca de ponto flutuante em software, usada pela simulação das extensões F/D/Q |

## 1. Dependências

O Spike é compilado do código-fonte e não precisa do `uv`.

### 1.1. Debian-like (`apt`)

```bash
sudo apt-get install -y build-essential git ca-certificates device-tree-compiler \
  libboost-regex-dev libboost-system-dev
```

Verificar o que já está instalado:
```bash
dpkg -s build-essential git ca-certificates device-tree-compiler libboost-regex-dev libboost-system-dev
```

### 1.2. RHEL-like (`dnf`/`yum`)

Em RHEL 8 ou mais novo, `yum` é um alias de `dnf`; os dois comandos são equivalentes.

```bash
sudo dnf install -y gcc gcc-c++ make git ca-certificates dtc boost-devel boost-regex boost-system
```

Se `boost-devel` ou `dtc` não forem encontrados, habilite o repositório `crb` (RHEL, Rocky, Alma 9) ou `powertools` (8) e repita:
```bash
sudo dnf config-manager --set-enabled crb   # ou powertools
```

Verificar o que já está instalado:
```bash
rpm -q gcc gcc-c++ make git ca-certificates dtc boost-devel boost-regex boost-system
```

## 2. Criar o diretório do cache e o código-fonte

`/opt/riscv-foundation` é o diretório de cache compartilhado das ferramentas RISC-V; ajuste o nome à sua máquina. O Spike fica em `/opt/riscv-foundation/spike`, e o arquivo `.tag` dentro dele guarda o hash do commit do
[riscv-software-src/riscv-isa-sim](https://github.com/riscv-software-src/riscv-isa-sim)
que gerou o conteúdo.

Numa workstation com o usuário `runner` (ver [RUNNER_SETUP.md](../RUNNER_SETUP.md),
seção 3), siga a seção 2.1; numa máquina de teste, sem esse usuário, siga a seção 2.2.

### 2.1. Workstation com runner

O diretório pertence a `runner:runner` e tem setgid. Numa máquina que já tem o runner configurado ele já existe; caso contrário:

```bash
sudo mkdir -p /opt/riscv-foundation
sudo chown runner:runner /opt/riscv-foundation
sudo chmod 2775 /opt/riscv-foundation
```

### 2.2. Máquina de teste, sem o usuário `runner`

O build roda via `sudo`, e o diretório fica com dono `root:root` e modo `755`:

```bash
sudo mkdir -p /opt/riscv-foundation
sudo chmod 755 /opt/riscv-foundation
```

### 2.3. Clonar ou atualizar o código-fonte

Este script e o da seção 3 rodam de acordo com o dono escolhido nas seções
2.1/2.2:

- Numa **workstation (seção 2.1)**, rode como o usuário `runner` (ou alguém do grupo
  dele):
  ```bash
  sudo -u runner bash -c '<script>'
  ```
- Numa **máquina de teste (seção 2.2)**, rode via `sudo`:
  ```bash
  sudo bash -c '<script>'
  ```

O código-fonte fica em `/opt/riscv-foundation/riscv-isa-sim`, ao lado do
`spike` do cache. Se `SRC_DIR` ainda não existir, o script clona o branch
padrão do repositório; se já existir de uma execução anterior, dá um `pull`
para trazer os commits novos, sem precisar reclonar. Antes do `pull`, ele desfaz a
edição que a seção 3 faz em `riscv/platform.h`, para não conflitar com o upstream:

```bash
set -euo pipefail
SRC_DIR=/opt/riscv-foundation/riscv-isa-sim

if [ -d "$SRC_DIR/.git" ]; then
  git -C "$SRC_DIR" checkout -- riscv/platform.h
  git -C "$SRC_DIR" pull --ff-only
else
  git clone https://github.com/riscv-software-src/riscv-isa-sim "$SRC_DIR"
fi
git -C "$SRC_DIR" submodule update --init --depth 1 berkeley-softfloat-3
```

## 3. Compilar e instalar no cache

Rode como o mesmo dono da seção 2.3. Com `SRC_DIR` já atualizado, este passo
confere se o cache precisa ser atualizado e, se sim, compila e instala:

```bash
set -euo pipefail
CACHE_DIR=/opt/riscv-foundation/spike
SRC_DIR=/opt/riscv-foundation/riscv-isa-sim
TAG="$(git -C "$SRC_DIR" rev-parse HEAD)-debug-start"
git -C "$SRC_DIR" checkout -- riscv/platform.h

if [ "$(cat "$CACHE_DIR/.tag" 2>/dev/null)" = "$TAG" ]; then
  echo "O cache já está em $TAG, nada a fazer"
  exit 0
fi

BUILD_DIR=$(mktemp -d -p /var/tmp riscv-isa-sim-build.XXXXXX)
trap "rm -rf \"$BUILD_DIR\"" EXIT
cd "$BUILD_DIR"

rm -rf "$CACHE_DIR" && mkdir -p "$CACHE_DIR"
"$SRC_DIR/configure" --prefix="$CACHE_DIR"
make -j"$(nproc)"
cp spike spike-debug
sed -i "s/^#define DEBUG_START .*/#define DEBUG_START        0x70000000/" "$SRC_DIR/riscv/platform.h"
make -j"$(nproc)"
make install
install -m 0755 spike-debug "$CACHE_DIR/bin/spike-debug"
echo "$TAG" > "$CACHE_DIR/.tag"
```

- `--prefix` aponta para o próprio cache, e o `make install` instala os binários ali.
- O build roda fora da árvore do código-fonte, em `/var/tmp`.
- `DEBUG_START` (em `riscv/platform.h`) é o endereço do módulo de debug do Spike. O `spike-debug` é compilado com o valor original, `0x0`, e o `spike` com `0x70000000`, para não se sobrepor a uma memória de instruções do alvo em `0x0`. O sufixo `-debug-start` no `.tag` marca um cache compilado com essa edição.
- O `.tag` é gravado por último.

## 4. Verificar

```bash
cat /opt/riscv-foundation/spike/.tag
/opt/riscv-foundation/spike/bin/spike --help
/opt/riscv-foundation/spike/bin/spike --isa=rv32im -m0x0:0x10000 --pc=0 \
  --disable-dtb /dev/null 2>&1 | grep overlap
```

O `.tag` deve terminar em `-debug-start`, e o `grep` não deve imprimir nada.

## 5. PATH global

Adiciona os binários do Spike ao `PATH` global, criando um wrapper
para cada um em `/usr/local/bin`:

```bash
for f in /opt/riscv-foundation/spike/bin/*; do
  [ -f "$f" ] || continue
  name=$(basename "$f")
  sudo rm -f "/usr/local/bin/$name"
  sudo tee "/usr/local/bin/$name" >/dev/null <<EOF
#!/bin/sh
exec "$f" "\$@"
EOF
  sudo chmod 755 "/usr/local/bin/$name"
done
```

Verificar:
```bash
which spike
```

Precisa rodar de novo só se uma versão nova adicionar um binário com nome
novo; os já existentes continuam apontando para o mesmo caminho.

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](../../../LICENSE).

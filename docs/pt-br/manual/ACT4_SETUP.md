# Instalando o ambiente do ACT4

As dependências para rodar a suíte ACT4 (riscv-arch-test, os Architectural Certification Tests), que são os pacotes Python de um commit do ACT4, entre eles o UDB (`riscv-udb`). O GCC RISC-V ([GCC_SETUP.md](GCC_SETUP.md)), o `uv` e o Python ([PYTHON_SETUP.md](PYTHON_SETUP.md)) e o Sail ([SAIL_SETUP.md](SAIL_SETUP.md)) são instalados antes. A instalação gera:

| Componente | Papel |
| :--- | :--- |
| `/opt/act-uv-cache` | Os pacotes Python desse commit, no cache do `uv` |

## 1. Dependências

### 1.1. Debian-like (`apt`)

Os comandos foram executados no Ubuntu 26.04.

```bash
sudo apt-get install -y make git ca-certificates
```

### 1.2. RHEL-like (`dnf`/`yum`)

Em RHEL 8 ou mais novo, `yum` é um alias de `dnf`; os dois comandos são equivalentes.

```bash
sudo dnf install -y make git ca-certificates
```

## 2. Compilar e instalar

Rode o script como root (por exemplo com `sudo -i`): ele escreve em `/opt` e, onde indicado, em `/usr/local/bin` e `/etc/profile.d`.

```bash
set -euo pipefail
ACT4_COMMIT=<commit do riscv/riscv-arch-test que o projeto fixa>

# diretório fixo em que qualquer usuário pode escrever
cat > /etc/profile.d/act4.sh <<'EOF'
export UV_CACHE_DIR=/opt/act-uv-cache
EOF
. /etc/profile.d/act4.sh
mkdir -p "$UV_CACHE_DIR"

BUILD_DIR=$(mktemp -d -p /var/tmp act4-build.XXXXXX)
trap "rm -rf \"$BUILD_DIR\"" EXIT
git init "$BUILD_DIR/act4"
git -C "$BUILD_DIR/act4" fetch --depth 1 https://github.com/riscv/riscv-arch-test "$ACT4_COMMIT"
git -C "$BUILD_DIR/act4" checkout FETCH_HEAD

(cd "$BUILD_DIR/act4" && uv sync --frozen --all-packages)

chmod -R a+rwX "$UV_CACHE_DIR"
```

- Defina `ACT4_COMMIT` como o commit do `riscv/riscv-arch-test` que o projeto fixa.
- `/etc/profile.d/act4.sh` aponta `UV_CACHE_DIR` para o diretório em todo shell, e qualquer usuário pode escrever nele.

Para atualizar, rode de novo o script da seção 2.

## 3. Verificar

O commit do ACT4 exige uma versão exata do Sail, a de `REQUIRED_SAIL_VERSION` em `framework/src/act/config.py` desse commit, e `sail_riscv_sim --version` precisa imprimir essa versão. Se a instalada é outra, rode o script de [SAIL_SETUP.md](SAIL_SETUP.md) com `VERSION` igual à exigida; sem uma release dessa versão, compile o commit do `riscv/sail-riscv` que a declara, como a [base-sail](../docker/base-sail.md).

```bash
sail_riscv_sim --version
```

Depois, no diretório do ACT4, a suíte é gerada, compilada e executada como na documentação do ACT4. O compilador da instalação é o `riscv32-unknown-elf-gcc`, então a configuração do DUT o nomeia:

```yaml
compiler_exe: riscv32-unknown-elf-gcc
objdump_exe: riscv32-unknown-elf-objdump
ref_model_exe: sail_riscv_sim
```

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](../../../LICENSE).

# dev_tools

`ghcr.io/<organização>/dev_tools` é o ambiente de desenvolvimento para um Dev Container: o último nível das imagens, a [`ci-act4`](ci-act4.md) (e portanto os níveis VHDL e ELF) mais o que se precisa para trabalhar dentro dela, e o usuário `dev`. A visão geral das imagens está em [README.md](README.md). Ela é construída a partir do `docker/dev-tools/Dockerfile` pelo workflow `CI images` e publicada para `linux/amd64` e `linux/arm64`.

## 1. O que ela soma à ci-act4

| Acréscimo | Detalhe |
| :--- | :--- |
| GTKWave | a ponta do branch `lts` (linha de manutenção 3.3, árvore GTK 3), copiado da imagem `base-gtkwave` para `/opt/gtkwave`; roda em Wayland nativo e em X11 |
| Usuário | `dev`, UID e GID 1001, com `/work` como diretório de trabalho |
| Ferramentas de compilação | `build-essential`, `pkg-config`, `gnat` |
| Bibliotecas do GTKWave | `libgtk-3-0t64`, `libjudydebian1`, `libbz2-1.0`, `liblzma5`, e para o EGL em tempo de execução `libegl1`, `libegl-mesa0`, `libgl1`, `libgl1-mesa-dri`, `adwaita-icon-theme` e `shared-mime-info` |
| Tcl | `tcl` (o `tclsh`), com que os testes do `riscv-tools` rodam os scripts Tcl do Quartus que ele gera |
| Globalização | `libicu78`, de que dependem os servidores .NET de extensões do editor, como a V4P |

O GHDL, o Yosys, o GCC RISC-V com picolibc, o GDB com Python e Guile, o OpenOCD (o servidor de depuração para a placa por USB Blaster ou FTDI e para o processador simulado por `jtag_vpi` ou `remote_bitbang`), o Spike, o Sail, as dependências do ACT4, o `uv`, o Python 3.14, o cocotb 2.1.0, as ferramentas de análise estática, o `shellcheck`, o `shfmt`, o `hadolint`, o `clang` com a `libclang`, o `clang-format`, o `clang-tidy`, o Rust com o alvo `riscv32i-unknown-none-elf`, `rustfmt`, `clippy`, `cargo-audit`, `cargo-deny` e `cargo-binutils` e os guias de contribuição em `/opt/org-guides` vêm da `ci-act4`. A [`ci-vhdl`](ci-vhdl.md) explica por que o Python é fixado em 3.14 (o cocotb o fixa). A imagem não tem o comando `pip` no `PATH`; um projeto Python instala as outras dependências com `uv sync`, que encontra esse Python.

As bibliotecas C e C++ prontas são só as da variante `rv32i/ilp32`. As outras são geradas na primeira compilação, em cerca de 2 minutos, e o `riscv-tools` as guarda em `build/libs` no projeto ([libs-build.md](libs-build.md)). Como essa pasta fica no diretório montado, ela sobrevive ao contêiner.

## 2. Como usar

Interativamente, com o diretório atual montado:

```bash
docker run --rm -it -v "$PWD:/work" ghcr.io/insper-riscv/dev_tools:latest
```

Em um `.devcontainer/devcontainer.json`:

```json
{
  "image": "ghcr.io/insper-riscv/dev_tools:latest",
  "remoteUser": "dev",
  "workspaceFolder": "/work",
  "workspaceMount": "source=${localWorkspaceFolder},target=/work,type=bind,consistency=cached"
}
```

### 2.1. Abrir o GTKWave

O GTKWave é a árvore GTK 3 da linha de manutenção 3.3, que tem backend Wayland. O `twinwave` e a opção `-X` embutem janelas com XEmbed, que só existe em X11, e não funcionam em Wayland; abrir um arquivo de forma de onda não usa nenhum dos dois.

O GTKWave precisa de uma tela. Em Wayland, passe o socket do compositor e o nome dele:

```bash
docker run --rm -it -v "$PWD:/work" \
  -v "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY:/tmp/$WAYLAND_DISPLAY" \
  -e XDG_RUNTIME_DIR=/tmp -e WAYLAND_DISPLAY="$WAYLAND_DISPLAY" \
  --user "$(id -u):$(id -g)" \
  ghcr.io/insper-riscv/dev_tools:latest gtkwave sim.ghw
```

Numa sessão X11, onde não há socket Wayland, monte o socket do X e passe o `DISPLAY`: `-v /tmp/.X11-unix:/tmp/.X11-unix -e DISPLAY`. Para forçar um backend, defina `GDK_BACKEND=wayland` ou `GDK_BACKEND=x11`.

Num daemon do Docker que remapeia user namespaces (`userns-remap`), o usuário do host aparece como `nobody` dentro do contêiner e não consegue usar o socket nem o diretório montado: acrescente `--userns=host` ao comando.

## 3. Publicação

| Item | Valor |
| :--- | :--- |
| Receita | `docker/dev-tools/Dockerfile` |
| Workflow | `CI images`, jobs `plan-dev_tools` e `devtools` |
| Tags | `latest`, `sha-<commit do Infra>` e `act4-<12 do digest da ci-act4>-gtkwave-<nome>` |
| Rótulo | `gtkwave.commit` |
| Agenda | no mesmo run da `ci-act4`, logo depois dela; um GTKWave novo entra no run das 03:00 UTC |

A imagem é montada a partir da `ci-act4` mais recente e da `base-gtkwave` mais recente, então uma versão nova de qualquer uma gera uma imagem nova. A tag longa nomeia o digest da `ci-act4` porque qualquer nível abaixo dela pode mudar sem que o commit do GTKWave mude, e uma combinação que já tem imagem não é construída de novo. As regras que toda imagem montada segue, como esperar o que ela copia e um workflow em andamento, estão na seção 4 da [visão geral das imagens](README.md).

O GTKWave vem da [`base-gtkwave`](base-gtkwave.md); um run do workflow `GTKWave image` não dispara o `CI images`, e a `dev_tools` pega o GTKWave novo no próximo run do `CI images`, às 03:00 UTC ou à mão com `from_level` em `devtools`.

Antes de publicar, o workflow confere que a imagem roda como o usuário `dev` em `/work`, que o GHDL, o Sail, o GCC RISC-V, o `uv`, o Python com cocotb e uma compilação nativa funcionam, e que o GTKWave tem todas as suas bibliotecas.

## 4. Execução manual

| Campo | Significado |
| :--- | :--- |
| `from_level` | o nível a partir do qual reconstruir (`vhdl`, `elf`, `act4` ou `devtools`): ele e os de cima são reconstruídos, os de baixo são reaproveitados |

## 5. Construindo localmente

```bash
docker build -f docker/dev-tools/Dockerfile -t dev_tools \
  --build-arg ACT4_IMAGE=ci-act4 --build-arg GTKWAVE_IMAGE=base-gtkwave .
```

| Argumento | Padrão | Significado |
| :--- | :--- | :--- |
| `ACT4_IMAGE` | `ci-act4:latest` | o nível abaixo |
| `GTKWAVE_IMAGE` | `base-gtkwave:latest` | de onde vem o GTKWave |

---

Copyright 2026 Insper. Licenciado sob a [Apache License, Version 2.0](../../../LICENSE).

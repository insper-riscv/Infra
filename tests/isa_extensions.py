"""Confere que cada extensão da Fase 1 vira instrução em C, C++ e Rust.

Roda dentro da ``ci-elf``: compila cada caso de ``isa_extensions.toml``
nas três linguagens, desmonta o objeto e procura as instruções
esperadas.

    uv run --no-project tests/isa_extensions.py [<nome>...]
"""

# /// script
# requires-python = ">=3.14"
# dependencies = []
# ///

from __future__ import annotations

import asyncio
import os
import re
import sys
import tempfile
import tomllib
from pathlib import Path
from typing import NamedTuple, cast

CASES = Path(__file__).with_suffix(".toml")
TOOL = "riscv32-unknown-elf-"
# O alvo que a imagem traz pré-compilado; os outros usam build-std.
PREBUILT = "riscv32i-unknown-none-elf"
C_FLAGS = ["-Os", "-c", "-Wall", "-Wextra", "-Werror"]
CXX_FLAGS = ["-std=gnu++23", "-fno-exceptions", "-fno-rtti"]


class Case(NamedTuple):
    """Uma extensão e os fontes que a exercitam."""

    name: str
    march: str
    expect: list[str]
    c: str
    rust: str
    mabi: str = "ilp32"
    target: str = PREBUILT
    rustf: str = ""
    asm: str = ""


def load() -> list[Case]:
    """Lê os casos do arquivo TOML.

    Returns
    -------
    list[Case]
        Os casos, na ordem do arquivo.
    """
    data = tomllib.loads(CASES.read_text(encoding="utf-8"))
    rows = cast("list[dict[str, str | list[str]]]", data["case"])
    return [parse(row) for row in rows]


def parse(row: dict[str, str | list[str]]) -> Case:
    """Monta um caso a partir de uma tabela do TOML.

    Parameters
    ----------
    row : dict[str, str | list[str]]
        A tabela do caso.

    Returns
    -------
    Case
        O caso.
    """
    text = {key: value for key, value in row.items() if isinstance(value, str)}
    expect = row["expect"]
    if not isinstance(expect, list):
        raise TypeError(f"{text['name']}: expect must be a list")
    return Case(
        name=text["name"],
        march=text["march"],
        expect=expect,
        c=text["c"],
        rust=text["rust"],
        mabi=text.get("mabi", "ilp32"),
        target=text.get("target", PREBUILT),
        rustf=text.get("rustf", ""),
        asm=text.get("asm", ""),
    )


async def execute(
    command: list[str], cwd: Path, env: dict[str, str]
) -> tuple[int | None, str, str]:
    """Roda um programa sem shell e devolve status, saída e erros.

    Parameters
    ----------
    command : list[str]
        Programa e argumentos.
    cwd : Path
        Diretório de trabalho.
    env : dict[str, str]
        Ambiente.

    Returns
    -------
    tuple[int | None, str, str]
        Status, saída e erros.
    """
    process = await asyncio.create_subprocess_exec(
        *command,
        cwd=cwd,
        env=env,
        stdout=asyncio.subprocess.PIPE,
        stderr=asyncio.subprocess.PIPE,
    )
    output, errors = await process.communicate()
    return process.returncode, output.decode(), errors.decode()


def run(command: list[str], cwd: Path, env: dict[str, str]) -> str:
    """Roda um comando e devolve a saída, ou falha com o erro dele.

    Parameters
    ----------
    command : list[str]
        Programa e argumentos.
    cwd : Path
        Diretório de trabalho.
    env : dict[str, str]
        Ambiente.

    Returns
    -------
    str
        A saída padrão.
    """
    status, output, errors = asyncio.run(execute(command, cwd, env))
    if status != 0:
        raise RuntimeError(f"{command[0]} failed:\n{errors}")
    return output


def missing(binary: Path, expect: list[str]) -> list[str]:
    """Lista as instruções esperadas que o objeto não tem.

    Parameters
    ----------
    binary : Path
        O objeto compilado.
    expect : list[str]
        Padrões de instrução.

    Returns
    -------
    list[str]
        Os padrões não encontrados.
    """
    listing = run(
        [f"{TOOL}objdump", "-d", "-M", "no-aliases", str(binary)],
        binary.parent,
        dict(os.environ),
    )
    # Uma linha de instrução é endereço, bytes, mnemônico e operandos,
    # separados por tabulação.
    columns = [line.split("\t", 2) for line in listing.splitlines()]
    found = [
        parts[-1].replace("\t", " ") + " "
        for parts in columns
        if len(parts) > 1 and parts[0].rstrip().endswith(":")
    ]
    return [
        pattern
        for pattern in expect
        if not any(re.match(pattern, instruction) for instruction in found)
    ]


def build_c(case: Case, work: Path, compiler: str, suffix: str) -> Path:
    """Compila o fonte C do caso como C ou como C++.

    Parameters
    ----------
    case : Case
        O caso.
    work : Path
        Pasta de trabalho.
    compiler : str
        gcc ou g++.
    suffix : str
        Extensão do fonte.

    Returns
    -------
    Path
        O objeto.
    """
    source = work / f"case{suffix}"
    source.write_text(case.c + "\n", encoding="utf-8")
    output = work / f"case{suffix}.o"
    standard = CXX_FLAGS if suffix == ".cc" else ["-std=gnu23"]
    command = [f"{TOOL}{compiler}", f"-march={case.march}"]
    command += [f"-mabi={case.mabi}", *standard, *C_FLAGS]
    run([*command, str(source), "-o", str(output)], work, dict(os.environ))
    return output


def build_rust(case: Case, work: Path) -> Path:
    """Compila o fonte Rust do caso, com ``build-std`` se preciso.

    Parameters
    ----------
    case : Case
        O caso.
    work : Path
        Pasta de trabalho.

    Returns
    -------
    Path
        O objeto ou a rlib.
    """
    source = work / "src" / "lib.rs"
    source.parent.mkdir(exist_ok=True)
    source.write_text("#![no_std]\n" + case.rust, encoding="utf-8")
    flags = ["-Copt-level=s", "-Cpanic=abort"]
    flags += [f"-Ctarget-feature={case.rustf}"] if case.rustf else []
    if case.target == PREBUILT:
        output = work / "case.rs.o"
        command = ["rustc", "--edition=2024", "--crate-type=lib"]
        command += ["--emit=obj", "--target", case.target, *flags]
        command += ["-o", str(output), str(source)]
        run(command, work, dict(os.environ))
        return output
    (work / "Cargo.toml").write_text(
        '[package]\nname = "isa"\nversion = "0.0.0"\nedition = "2024"\n',
        encoding="utf-8",
    )
    env = dict(os.environ, RUSTC_BOOTSTRAP="1", RUSTFLAGS=" ".join(flags))
    command = ["cargo", "build", "--quiet", "--offline", "--release"]
    command += ["-Zbuild-std=core", "--target", case.target]
    run(command, work, env)
    return work / "target" / case.target / "release" / "libisa.rlib"


def check(case: Case) -> list[str]:
    """Compila o caso nas três linguagens e devolve as falhas.

    Parameters
    ----------
    case : Case
        O caso.

    Returns
    -------
    list[str]
        As falhas.
    """
    failures: list[str] = []
    with tempfile.TemporaryDirectory() as folder:
        work = Path(folder)
        builders = {
            "C": lambda: build_c(case, work, "gcc", ".c"),
            "C++": lambda: build_c(case, work, "g++", ".cc"),
            "Rust": lambda: build_rust(case, work),
        }
        for language, build in builders.items():
            try:
                absent = missing(build(), case.expect)
            except RuntimeError as error:
                failures.append(f"{case.name} {language}: {error}")
                continue
            if absent:
                failures.append(f"{case.name} {language}: no {absent}")
    return failures


def main(names: list[str]) -> int:
    """Roda os casos pedidos, ou todos, e devolve o status de saída.

    Parameters
    ----------
    names : list[str]
        Casos pedidos; vazio roda todos.

    Returns
    -------
    int
        O status de saída.
    """
    cases = [c for c in load() if not names or c.name in names]
    failures: list[str] = []
    for case in cases:
        found = check(case)
        failures += found
        how = f" (asm: {case.asm})" if case.asm else ""
        print(f"{'FAIL' if found else 'ok'}\t{case.name}{how}")
    for failure in failures:
        print(failure, file=sys.stderr)
    print(f"{len(cases)} extensions, {len(failures)} failures")
    return 1 if failures or not cases else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

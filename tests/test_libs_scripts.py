"""Testes dos scripts das bibliotecas sob demanda, sem a toolchain.

Cobrem a escolha do conjunto pré-compilado (``libs-set.sh``), a redução
do fonte do GCC (``gcc-min-tree.sh``) e a validação dos argumentos do
``libs-build.sh``, com um compilador falso que só imprime a lista de
variantes. A geração de uma variante de verdade, comparada com a
pré-compilada, é do ``tests/libs-build-md5.sh``, que precisa da imagem
``ci-elf``. Rodam com ``uv run pytest tests``.
"""

from __future__ import annotations

import asyncio
import shutil
import tempfile
import unittest
from dataclasses import dataclass
from pathlib import Path
from typing import override

SCRIPTS = Path(__file__).resolve().parent.parent / "scripts"
USAGE_ERROR = 2

# Os scripts que o libs-build lê para gerar uma variante.
DIGEST_SCRIPTS = (
    "libs-build.sh",
    "cxx-libs-wrappers.sh",
    "cxx-libs-batch.sh",
    "libs-debug-flags.sh",
    "libs-build-picolibc.sh",
    "libs-build-cxx.sh",
    "libs-build-threads.sh",
    "libs-build-libgcc.sh",
    "libs-build-stamp.sh",
)

# A lista de variantes de um GCC pequeno: a raiz, a base E, A, B, float
# com os dois ABIs e RV64.
MULTILIB = """\
.;
rv32e/ilp32e;@march=rv32e@mabi=ilp32e
rv32ic_zca/ilp32;@march=rv32ic_zca@mabi=ilp32
rv32im_zmmul/ilp32;@march=rv32im_zmmul@mabi=ilp32
rv32ima_zmmul_zaamo_zalrsc/ilp32;@march=rv32ima@mabi=ilp32
rv32imc_zmmul_zca_zba_zbb_zbs/ilp32;@march=rv32imc_zba_zbb_zbs@mabi=ilp32
rv32ifd_zicsr/ilp32;@march=rv32ifd_zicsr@mabi=ilp32
rv32ifd_zicsr/ilp32d;@march=rv32ifd_zicsr@mabi=ilp32d
rv32imafdc_zicsr_zmmul_zaamo_zalrsc_zca_zcd_zcf/ilp32d;@march=x@mabi=ilp32d
rv32i_zmmul/ilp32;@march=rv32i_zmmul@mabi=ilp32
rv32e_zmmul/ilp32e;@march=rv32e_zmmul@mabi=ilp32e
rv32em_zmmul/ilp32e;@march=rv32em_zmmul@mabi=ilp32e
rv64im_zmmul/lp64;@march=rv64im_zmmul@mabi=lp64
rv64imafdc_zicsr_zmmul_zaamo_zalrsc_zca_zcd/lp64d;@march=x@mabi=lp64d
rv64ifd_zicsr/lp64d;@march=rv64ifd_zicsr@mabi=lp64d
rv64ifd_zicsr/lp64;@march=rv64ifd_zicsr@mabi=lp64
"""

# (largura, conjunto) -> quantas variantes entram.
SET_COUNTS = {
    ("32", "full"): 12,
    ("32", "small"): 9,
    ("32", "tiny"): 5,
    ("32", "act4"): 8,
    ("64", "act4"): 0,
    ("32", "default"): 1,
    ("64", "default"): 0,
    ("32", "none"): 0,
    ("64", "full"): 4,
    ("64", "small"): 3,
    ("64", "tiny"): 2,
}

# O fonte de GCC falso: o que a redução mantém e o que descarta.
GCC_FILES = [
    "configure",
    "Makefile.in",
    "gcc/configure",
    "gcc/configure.tgt",
    "gcc/DATESTAMP",
    "gcc/DEV-PHASE",
    "gcc/cp/config-lang.in",
    "gcc/ada/gcc-interface/config-lang.in",
    "gcc/cp/parser.cc",
    "contrib/relpath.sh",
    "contrib/other.sh",
    "gcc/config/riscv/riscv.h",
    "gcc/testsuite/t.h",
    "libstdc++-v3/src/a.cc",
    "libstdc++-v3/testsuite/Makefile.in",
    "libstdc++-v3/testsuite/t.cc",
    "libgcc/a.c",
    "config/a.m4",
    "include/a.h",
    "libiberty/a.c",
    "libbacktrace/a.c",
    "lto-plugin/a.c",
]


@dataclass(frozen=True)
class Result:
    """O resultado de um script: código de saída, stdout e stderr."""

    returncode: int
    stdout: str
    stderr: str


async def _spawn(cmd: list[str], cwd: Path | None) -> Result:
    """Roda o comando e espera o fim, sem tratar o status como erro.

    Parameters
    ----------
    cmd : list[str]
        O comando e os argumentos.
    cwd : Path or None
        Diretório de trabalho, ou None para o atual.

    Returns
    -------
    Result
        O que o comando devolveu.
    """
    proc = await asyncio.create_subprocess_exec(
        *cmd,
        stdout=asyncio.subprocess.PIPE,
        stderr=asyncio.subprocess.PIPE,
        cwd=cwd,
    )
    out, err = await proc.communicate()
    return Result(
        proc.returncode if proc.returncode is not None else -1,
        out.decode(),
        err.decode(),
    )


def run_script(name: str, *args: str, cwd: Path | None = None) -> Result:
    """Roda um script de ``scripts/`` com o bash.

    Parameters
    ----------
    name : str
        Nome do arquivo em ``scripts/``.
    *args : str
        Argumentos do script.
    cwd : Path or None, optional
        Diretório de trabalho, por padrão o atual.

    Returns
    -------
    Result
        Código de saída, stdout e stderr.
    """
    return asyncio.run(_spawn(["bash", str(SCRIPTS / name), *args], cwd))


class TmpTestCase(unittest.TestCase):
    """Base dos testes: um diretório temporário apagado no fim."""

    tmp: Path

    @override
    def setUp(self) -> None:
        """Cria o diretório temporário do teste."""
        self.tmp = Path(tempfile.mkdtemp(prefix="libs-scripts-"))
        self.addCleanup(shutil.rmtree, self.tmp, True)


class LibsSetTest(TmpTestCase):
    """Escolha do conjunto pré-compilado por ``libs-set.sh``."""

    tool: str

    @override
    def setUp(self) -> None:
        """Cria um ``riscv32-unknown-elf-gcc`` que imprime a lista."""
        super().setUp()
        lines = self.tmp / "multilib.txt"
        lines.write_text(MULTILIB)
        gcc = self.tmp / "riscv32-unknown-elf-gcc"
        gcc.write_text(f'#!/bin/bash\ncat "{lines}"\n')
        gcc.chmod(0o755)
        self.tool = str(self.tmp / "riscv32-unknown-elf")

    def dirs(self, width: str, name: str) -> list[str]:
        """Lista os diretórios de variante de um conjunto."""
        result = run_script("libs-set.sh", width, name, self.tool)
        self.assertEqual(result.returncode, 0, result.stderr)
        return [line.split(";")[0] for line in result.stdout.splitlines()]

    def test_set_sizes(self) -> None:
        """Cada conjunto tem as variantes esperadas da largura."""
        for (width, name), count in SET_COUNTS.items():
            with self.subTest(width=width, name=name):
                self.assertEqual(len(self.dirs(width, name)), count)

    def test_small_drops_a_and_b(self) -> None:
        """O conjunto small não tem variante com A nem com B."""
        joined = " ".join(self.dirs("32", "small"))
        self.assertNotIn("zaamo", joined)
        self.assertNotIn("zba_zbb_zbs", joined)
        self.assertIn("rv32e/ilp32e", joined)

    def test_tiny_keeps_only_natural_abis(self) -> None:
        """O conjunto tiny tem só a base I e o ABI natural do float."""
        self.assertEqual(
            self.dirs("32", "tiny"),
            [
                ".",
                "rv32ic_zca/ilp32",
                "rv32im_zmmul/ilp32",
                "rv32ifd_zicsr/ilp32d",
                "rv32i_zmmul/ilp32",
            ],
        )

    def test_act4_is_the_file_variants_and_no_rv64(self) -> None:
        """O act4 tem as variantes do arquivo e RV64 vazio."""
        self.assertEqual(
            self.dirs("32", "act4"),
            [
                ".",
                "rv32e/ilp32e",
                "rv32ic_zca/ilp32",
                "rv32im_zmmul/ilp32",
                "rv32imc_zmmul_zca_zba_zbb_zbs/ilp32",
                "rv32i_zmmul/ilp32",
                "rv32e_zmmul/ilp32e",
                "rv32em_zmmul/ilp32e",
            ],
        )
        self.assertEqual(self.dirs("64", "act4"), [])

    def test_every_set_keeps_the_root_variant(self) -> None:
        """A raiz das bibliotecas (rv32i) entra em todo conjunto."""
        for name in ("act4", "full", "small", "tiny"):
            with self.subTest(name=name):
                self.assertEqual(self.dirs("32", name)[0], ".")

    def test_width_without_variants_is_empty_not_an_error(self) -> None:
        """Um GCC só de RV32 dá uma lista vazia para 64 bits."""
        (self.tmp / "multilib.txt").write_text(".;\n")
        self.assertEqual(self.dirs("64", "full"), [])

    def test_bad_arguments_exit_with_2(self) -> None:
        """Largura, conjunto ou argumentos errados dão status 2."""
        for args in (
            ("16", "full", self.tool),
            ("32", "huge", self.tool),
            ("32",),
            (),
        ):
            with self.subTest(args=args):
                result = run_script("libs-set.sh", *args)
                self.assertEqual(result.returncode, USAGE_ERROR)


class Act4FileTest(unittest.TestCase):
    """O arquivo de dados do conjunto act4."""

    def lines(self) -> list[str]:
        """Lê as variantes do arquivo, sem os comentários."""
        text = (SCRIPTS / "libs-set-act4.txt").read_text()
        return [x for x in text.splitlines() if x and not x.startswith("#")]

    def test_has_the_root_and_the_full_profiles(self) -> None:
        """Tem a raiz e as variantes dos perfis completos I e E."""
        lines = self.lines()
        self.assertIn(".", lines)
        self.assertIn("rv32imc_zmmul_zca_zba_zbb_zbs/ilp32", lines)
        self.assertIn("rv32emc_zmmul_zca_zba_zbb_zbs/ilp32e", lines)

    def test_lines_are_unique_rv32_directories(self) -> None:
        """Cada linha é uma variante de RV32 com ABI, sem repetição."""
        lines = self.lines()
        self.assertEqual(len(lines), len(set(lines)))
        for line in lines:
            with self.subTest(line=line):
                self.assertRegex(line, r"^(\.|rv32[ie][a-z0-9_]*/ilp32e?)$")


class MinTreeTest(TmpTestCase):
    """Redução do fonte do GCC por ``gcc-min-tree.sh``."""

    src: Path

    def make_source(self, version: str) -> None:
        """Monta um fonte de GCC falso na versão dada."""
        self.src = self.tmp / "gcc"
        for name in GCC_FILES:
            path = self.src / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text("x\n")
        (self.src / "gcc" / "BASE-VER").write_text(f"{version}\n")

    def test_keeps_what_libstdcxx_asks_and_prunes_the_rest(self) -> None:
        """A árvore reduzida tem o que a libstdc++ pede e só isso."""
        self.make_source("16.1.0")
        dest = self.tmp / "min"
        result = run_script(
            "gcc-min-tree.sh", str(self.src), str(dest), "16.1.0"
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        kept = {
            p.relative_to(dest).as_posix()
            for p in dest.rglob("*")
            if p.is_file()
        }
        wanted = {
            "gcc/config/riscv/riscv.h",
            "libstdc++-v3/src/a.cc",
            "libstdc++-v3/testsuite/Makefile.in",
            "gcc/ada/gcc-interface/config-lang.in",
            "contrib/relpath.sh",
            "configure",
        }
        dropped = {
            "gcc/testsuite/t.h",
            "libstdc++-v3/testsuite/t.cc",
            "gcc/cp/parser.cc",
            "contrib/other.sh",
            "lto-plugin/a.c",
        }
        self.assertTrue(wanted <= kept, wanted - kept)
        self.assertFalse(dropped & kept, dropped & kept)

    def test_rejects_another_gcc_version(self) -> None:
        """Um fonte de outra versão que a do compilador falha alto."""
        self.make_source("16.2.0")
        result = run_script(
            "gcc-min-tree.sh", str(self.src), str(self.tmp / "m"), "16.1.0"
        )
        self.assertEqual(result.returncode, USAGE_ERROR)
        self.assertIn("16.2.0", result.stderr)

    def test_fails_when_a_directory_is_gone(self) -> None:
        """Uma pasta que o GCC deixou de ter faz falhar dizendo qual."""
        self.make_source("16.1.0")
        for path in (self.src / "libbacktrace").iterdir():
            path.unlink()
        (self.src / "libbacktrace").rmdir()
        result = run_script(
            "gcc-min-tree.sh", str(self.src), str(self.tmp / "m")
        )
        self.assertEqual(result.returncode, USAGE_ERROR)
        self.assertIn("libbacktrace", result.stderr)


class LibsBuildArgumentsTest(TmpTestCase):
    """Validação dos argumentos de ``libs-build.sh``."""

    def test_rejects_values_outside_the_allowed_lists(self) -> None:
        """Valores fora da lista dão status 2, antes do build."""
        bad = (
            ("--march", "rv32imc", "--mabi", "ilp32", "--width", "16"),
            ("--march", "rv64imc", "--mabi", "lp64", "--width", "32"),
            ("--march", "rv32imc;ls", "--mabi", "ilp32", "--width", "32"),
            ("--march", "rv32imc", "--mabi", "lp64", "--width", "32"),
            ("--march", "rv32imc", "--mabi", "ilp32", "--width", "32"),
            (
                "--march",
                "rv32imc",
                "--mabi",
                "ilp32",
                "--width",
                "32",
                "--out",
                "o",
                "--threads",
                "win32",
            ),
            (
                "--march",
                "rv32imc",
                "--mabi",
                "ilp32",
                "--width",
                "32",
                "--out",
                "o",
                "--threads",
                "posix",
            ),
            ("--march", "rv32imc", "--bogus"),
        )
        for args in bad:
            with self.subTest(args=args):
                result = run_script("libs-build.sh", *args, cwd=self.tmp)
                self.assertEqual(result.returncode, USAGE_ERROR)
                self.assertFalse(list(self.tmp.iterdir()))


class LibsBuildDigestTest(TmpTestCase):
    """``libs-build.sh --digest``, que o Tools põe na chave do cache."""

    def digest(self) -> str:
        """Roda a cópia dos scripts em ``tmp`` com ``--digest``."""
        script = str(self.tmp / "libs-build.sh")
        result = asyncio.run(_spawn(["bash", script, "--digest"], None))
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertRegex(result.stdout, r"^[0-9a-f]{64}\n$")
        return result.stdout

    def test_any_script_of_the_generation_changes_it(self) -> None:
        """Mudar um script lido pelo ``libs-build`` muda o resumo."""
        shutil.copytree(SCRIPTS, self.tmp, dirs_exist_ok=True)
        before = self.digest()
        for name in DIGEST_SCRIPTS:
            with self.subTest(name=name):
                with (self.tmp / name).open("a") as stream:
                    stream.write("# outra versao\n")
                after = self.digest()
                self.assertNotEqual(after, before)
                before = after


class SchedYieldTest(TmpTestCase):
    """A macro do ``yield`` no ``c++config.h`` das threads ``posix``."""

    def define(self, line: str) -> tuple[int, str]:
        """Roda ``define_sched_yield`` num arquivo com a linha."""
        config = self.tmp / "c++config.h"
        config.write_text(f"{line}\n")
        script = 'source "$1"; define_sched_yield "$2"'
        library = str(SCRIPTS / "libs-build-cxx.sh")
        cmd = ["bash", "-c", script, "bash", library, str(config)]
        result = asyncio.run(_spawn(cmd, None))
        return result.returncode, config.read_text()

    def test_defines_the_macro_left_undefined(self) -> None:
        """O ``#undef`` comentado do configure vira um ``#define``."""
        status, text = self.define("/* #undef _GLIBCXX_USE_SCHED_YIELD */")
        self.assertEqual(status, 0)
        self.assertEqual(text, "#define _GLIBCXX_USE_SCHED_YIELD 1\n")

    def test_fails_without_the_line_of_the_macro(self) -> None:
        """Um cabeçalho sem a linha da macro faz a geração falhar."""
        status, _ = self.define("#define OTHER 1")
        self.assertNotEqual(status, 0)


if __name__ == "__main__":
    unittest.main()

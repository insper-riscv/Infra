"""Testes dos módulos de ``scripts/libs_build``, sem a toolchain."""

import asyncio
import json
import shutil
import unittest
from pathlib import Path
from typing import override
from unittest.mock import patch

import gcc_multilib
from libs_build.batch import drop_default_variant
from libs_build.context import TUPLE, Context, LibsError, Variant, rooted
from libs_build.cxx import CxxOutput, find_headers
from libs_build.cxx_libs import job_count
from libs_build.debug_flags import debug_flags
from libs_build.picolibc import cross_file
from libs_build.stamp import write_stamp
from libs_build.threads import check_threads, define_sched_yield
from libs_build.wrappers import write_wrappers
from test_libs_scripts import TmpTestCase

ALL_VARIANTS = 384
WIDTH_VARIANTS = 192
MACRO = "_GLIBCXX_USE_SCHED_YIELD"


class TmpCase(TmpTestCase):
    """Base dos testes: um prefixo falso num diretório temporário."""

    ctx: Context

    @override
    def setUp(self) -> None:
        """Cria o prefixo com um gcc que diz a versão 16.1.0."""
        super().setUp()
        prefix = self.tmp / "prefix"
        (prefix / "bin").mkdir(parents=True)
        (prefix / TUPLE / "bin").mkdir(parents=True)
        (prefix / TUPLE / "bin" / "as").write_text("")
        gcc = prefix / "bin" / f"{TUPLE}-gcc"
        gcc.write_text("#!/bin/bash\necho 16.1.0\n")
        gcc.chmod(0o755)
        work = self.tmp / "work"
        work.mkdir()
        self.ctx = Context(prefix, self.tmp / "gcc", work, 1)


class MultilibTest(unittest.TestCase):
    """A lista de variantes que o GCC é construído com ela."""

    def test_counts(self) -> None:
        """Cada largura tem metade das variantes."""
        count = sum(1 for _ in gcc_multilib.variants_of(32))
        self.assertEqual(count, WIDTH_VARIANTS)
        both = [v for w in (32, 64) for v in gcc_multilib.variants_of(w)]
        self.assertEqual(len(both), ALL_VARIANTS)
        self.assertEqual(len(set(both)), ALL_VARIANTS)

    def test_abis_follow_the_base_and_the_float(self) -> None:
        """A base E só tem o ABI e, sem D; a I tem os ABIs do float."""
        self.assertEqual(gcc_multilib.abis_of(32, "e", "fd"), [])
        self.assertEqual(gcc_multilib.abis_of(64, "e", "f"), ["lp64e"])
        self.assertEqual(
            gcc_multilib.abis_of(32, "i", "fd"),
            ["ilp32", "ilp32f", "ilp32d"],
        )

    def test_first_variant(self) -> None:
        """A primeira variante é a base I sem nenhuma extensão."""
        first = next(gcc_multilib.variants_of(32))
        self.assertEqual(first, "rv32i-ilp32--")


class SchedYieldTest(TmpCase):
    """A macro do ``yield`` no ``c++config.h`` das threads ``posix``."""

    def define(self, line: str) -> str:
        """Roda ``define_sched_yield`` num arquivo com a linha."""
        config = self.tmp / "c++config.h"
        config.write_text(f"{line}\n", encoding="utf-8")
        define_sched_yield(config)
        return config.read_text(encoding="utf-8")

    def test_defines_the_macro_left_undefined(self) -> None:
        """O ``#undef`` comentado do configure vira um ``#define``."""
        text = self.define(f"/* #undef {MACRO} */")
        self.assertEqual(text, f"#define {MACRO} 1\n")

    def test_fails_without_the_line_of_the_macro(self) -> None:
        """Um cabeçalho sem a linha da macro faz a geração falhar."""
        with self.assertRaises(LibsError):
            self.define("#define OTHER 1")


class ThreadsTest(TmpCase):
    """A conferência de ``--threads`` e do ``pthread.h``."""

    def test_single_is_the_default(self) -> None:
        """Sem nada, o modelo é single."""
        env: dict[str, str] = {}
        check_threads(env)
        self.assertEqual(env["LIBS_THREADS"], "single")

    def test_posix_needs_the_header(self) -> None:
        """O posix sem o ``pthread.h`` falha com status 2."""
        env = {"LIBS_THREADS": "posix", "LIBS_PTHREAD_INCLUDE": str(self.tmp)}
        with self.assertRaises(LibsError) as caught:
            check_threads(env)
        self.assertEqual(caught.exception.status, 2)
        (self.tmp / "pthread.h").write_text("x\n")
        check_threads(env)
        self.assertEqual(env["ac_cv_type_pthread_rwlock_t"], "no")

    def test_unknown_model_fails(self) -> None:
        """Um modelo fora da lista falha com status 2."""
        with self.assertRaises(LibsError):
            check_threads({"LIBS_THREADS": "win32"})


class WrappersTest(TmpCase):
    """Os wrappers que o configure e o make recebem."""

    def test_writes_executables_and_the_tool_links(self) -> None:
        """Escreve os quatro wrappers e o ar e o ranlib trocados."""
        write_wrappers(self.ctx)
        wrap = self.ctx.work / "wrap"
        for name in ("wrap-gcc", "wrap-g++", "wrap-ar", "wrap-ranlib"):
            self.assertTrue((wrap / name).stat().st_mode & 0o100, name)
        gcc = (wrap / "wrap-g++").read_text()
        self.assertIn(f"{self.ctx.tool}-g++", gcc)
        self.assertNotIn("@TOOL@", gcc)
        self.assertNotIn("@LANG@", gcc)
        btt = self.ctx.work / "btt"
        self.assertEqual((btt / "ar").resolve(), (wrap / "wrap-ar").resolve())
        self.assertTrue((btt / "as").is_symlink())


class FlagsTest(TmpCase):
    """Os flags de depuração e o arquivo cross da picolibc."""

    def test_debug_flags_map_the_paths(self) -> None:
        """Fonte, construção e cabeçalhos viram caminhos fixos."""
        build = self.tmp / "build"
        flags = asyncio.run(
            debug_flags(self.ctx, build, ".;\nrv32e/ilp32e;@march=x\n")
        )
        headers = f"{self.ctx.prefix}/{TUPLE}/include/c++/16.1.0"
        self.assertTrue(flags.startswith("-g "))
        self.assertIn(f"{self.ctx.src}=/gcc-src/gcc", flags)
        self.assertIn(f"{build}=/gcc-src/build", flags)
        self.assertIn(
            f"{build}/{TUPLE}/rv32e/ilp32e/libstdc++-v3/include={headers}",
            flags,
        )
        self.assertNotIn(f"{TUPLE}/./libstdc++", flags)

    def test_cross_file_for_rv64(self) -> None:
        """Em RV64 entra o ``medany`` e o ``-B`` da libgcc própria."""
        self.ctx.env["LIBS_GCC_B"] = "/gccb"
        variant = Variant("rv64im", "lp64", 64, self.tmp)
        text = cross_file(self.ctx, variant)
        self.assertIn("cpu_family = 'riscv64'", text)
        self.assertIn("'-mcmodel=medany'", text)
        self.assertIn(", '-B/gccb/'", text)
        self.assertIn("'-march=rv64im', '-mabi=lp64'", text)


class BatchTest(TmpCase):
    """A poda da instalação de um lote."""

    def lay_out(self) -> Path:
        """Cria a instalação de um lote com a variante padrão."""
        folder = self.tmp / "batch"
        inst = rooted(folder / "inst", self.ctx.prefix) / TUPLE
        (inst / "lib").mkdir(parents=True)
        (inst / "lib" / "libstdc++.a").write_text("x")
        (inst / "lib" / "other.a").write_text("x")
        headers = inst / "include" / "c++" / "16.1.0" / TUPLE
        (headers / "bits").mkdir(parents=True)
        (headers / "rv32e").mkdir()
        return folder

    def test_non_root_batch_drops_the_default_variant(self) -> None:
        """Lote sem a raiz perde a ``libstdc++`` da raiz e os bits."""
        folder = self.lay_out()
        drop_default_variant(self.ctx, folder, "rv32e/ilp32e;x\n", 32)
        inst = rooted(folder / "inst", self.ctx.prefix) / TUPLE
        self.assertFalse((inst / "lib" / "libstdc++.a").exists())
        self.assertTrue((inst / "lib" / "other.a").exists())
        headers = inst / "include" / "c++" / "16.1.0" / TUPLE
        self.assertFalse((headers / "bits").exists())
        self.assertTrue((headers / "rv32e").exists())

    def test_root_batch_keeps_everything(self) -> None:
        """O lote da raiz em RV32 mantém o que instalou."""
        folder = self.lay_out()
        drop_default_variant(self.ctx, folder, ".;\n", 32)
        inst = rooted(folder / "inst", self.ctx.prefix) / TUPLE
        self.assertTrue((inst / "lib" / "libstdc++.a").exists())


class HeadersTest(TmpCase):
    """A escolha do ``c++config.h`` da variante construída."""

    def header(self, where: str) -> None:
        """Cria um ``bits/c++config.h`` sob a instalação do estágio."""
        root = rooted(self.tmp / "inst", self.ctx.prefix)
        bits = root / TUPLE / "include" / "c++" / "16.1.0" / where / "bits"
        bits.mkdir(parents=True)
        (bits / "c++config.h").write_text("x\n")

    def test_prefers_the_synthetic_variant_over_the_root(self) -> None:
        """O da linha sintética vale mais que o da raiz."""
        self.header(f"{TUPLE}/ondemand/ilp32")
        self.header(TUPLE)
        found = find_headers(self.ctx, self.tmp)
        self.assertIsNotNone(found)
        self.assertEqual(found.name if found else "", "ilp32")

    def test_falls_back_to_the_root(self) -> None:
        """Sem o da linha sintética, vale o da raiz."""
        self.header(TUPLE)
        found = find_headers(self.ctx, self.tmp)
        self.assertEqual(found.name if found else "", TUPLE)
        shutil.rmtree(self.tmp / "inst")
        self.assertIsNone(find_headers(self.ctx, self.tmp))


class JobsTest(unittest.TestCase):
    """O argumento ``jobs`` do ``cxx-libs``."""

    def test_values(self) -> None:
        """Aceita inteiro positivo e ``auto``; recusa o resto."""
        self.assertEqual(job_count("3"), 3)
        self.assertGreaterEqual(job_count("auto"), 1)
        for bad in ("0", "-1", "x", ""):
            with self.subTest(bad=bad), self.assertRaises(LibsError):
                job_count(bad)


class StampTest(TmpCase):
    """O ``stamp.json`` é válido com caminhos que pedem escape."""

    def test_paths_with_quotes_are_escaped(self) -> None:
        """Aspas e barra invertida no prefixo não quebram o arquivo."""
        prefix = self.tmp / 'a"b\\c'
        shutil.copytree(self.ctx.prefix, prefix)
        for name in (".tag", ".picolibc.tag"):
            (prefix / name).write_text("abc\n")
        (prefix / "libc.a").write_text("")
        ctx = Context(prefix, prefix, prefix, 1)
        variant = Variant("rv32i", "ilp32", 32, prefix)
        with patch("libs_build.stamp.copy_outputs"):
            asyncio.run(
                write_stamp(ctx, variant, CxxOutput(prefix, prefix), prefix)
            )
        stamp = json.loads((prefix / "stamp.json").read_text())
        self.assertEqual(
            stamp["sources"]["/src/gcc"], f"{prefix}/libs-src/gcc"
        )
        self.assertEqual(stamp["width"], 32)
        self.assertEqual(stamp["gcc_version"], "16.1.0")
        self.assertEqual(list(stamp["sha256"]), ["libc.a"])


if __name__ == "__main__":
    unittest.main()

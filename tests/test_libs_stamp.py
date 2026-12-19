"""Teste do ``stamp.json`` de ``scripts/libs-build-stamp.sh``."""

import asyncio
import json
import tempfile
import unittest
from pathlib import Path

STAMP = Path(__file__).resolve().parents[1] / "scripts/libs-build-stamp.sh"

SCRIPT = """
set -euo pipefail
source "$1"
copy_outputs() { :; }
prefix="$2" out="$2" tool="$2/gcc" march=rv32i mabi=ilp32 width=32
cmodel=medlow
write_stamp
"""


async def _bash(script: str, *args: str) -> int:
    """Roda um trecho de bash e devolve o status.

    Parameters
    ----------
    script : str
        O trecho.
    *args : str
        Os argumentos dele.

    Returns
    -------
    int
        O status de saída.
    """
    proc = await asyncio.create_subprocess_exec(
        "/bin/bash", "-c", script, "bash", *args
    )
    return await proc.wait()


class StampTest(unittest.TestCase):
    """O JSON continua válido com caminhos que pedem escape."""

    def test_paths_with_quotes_are_escaped(self) -> None:
        """Aspas e barra invertida no prefixo não quebram o arquivo."""
        with tempfile.TemporaryDirectory() as folder:
            prefix = Path(folder) / 'a"b\\c'
            prefix.mkdir()
            for name in (".tag", ".picolibc.tag"):
                (prefix / name).write_text("abc\n")
            (prefix / "libc.a").write_text("")
            gcc = prefix / "gcc-gcc"
            gcc.write_text("#!/bin/bash\necho 16.1.0\n")
            gcc.chmod(0o755)
            status = asyncio.run(_bash(SCRIPT, str(STAMP), str(prefix)))
            self.assertEqual(status, 0)
            stamp = json.loads((prefix / "stamp.json").read_text())
        self.assertEqual(
            stamp["sources"]["/src/gcc"], f"{prefix}/libs-src/gcc"
        )
        self.assertEqual(stamp["width"], 32)
        self.assertEqual(list(stamp["sha256"]), ["libc.a"])


if __name__ == "__main__":
    unittest.main()

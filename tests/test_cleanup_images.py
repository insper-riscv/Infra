"""Testes de cleanup-images.sh com `gh` e `docker` de mentira."""

import asyncio
import os
import shutil
import tempfile
import unittest
from pathlib import Path
from typing import override

SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "cleanup-images.sh"

GH = """#!/bin/bash
if [[ "$*" == *DELETE* ]]; then
  echo "$*" >>"$LOG"
  [[ "$*" != */versions/2 ]]
  exit
fi
echo '[{"id":1,"name":"sha256:top","created_at":"2000-01-01T00:00:00Z",
"metadata":{"container":{"tags":["latest"]}}},
{"id":2,"name":"sha256:old","created_at":"2000-01-01T00:00:00Z",
"metadata":{"container":{"tags":[]}}},
{"id":3,"name":"sha256:older","created_at":"2000-01-01T00:00:00Z",
"metadata":{"container":{"tags":[]}}},
{"id":4,"name":"sha256:attestation","created_at":"2000-01-01T00:00:00Z",
"metadata":{"container":{"tags":[]}}},
{"id":5,"name":"sha256:previous","created_at":"2000-01-01T00:00:00Z",
"metadata":{"container":{"tags":["previous"]}}}]'
"""

DOCKER = """#!/bin/bash
if [[ "$4" == *@sha256:top ]]; then
  echo '{"manifests":[{"digest":"sha256:child"}]}'
elif [[ "$4" == *@sha256:attestation ]]; then
  echo '{"subject":{"digest":"sha256:top"}}'
elif [[ "$4" == *@sha256:previous ]]; then
  echo '{"manifests":[]}'
else
  echo "ERROR: $CHILD_ERROR" >&2
  exit 1
fi
"""


async def _spawn(cmd: list[str], env: dict[str, str]) -> tuple[int, str, str]:
    """Roda o comando e devolve status, saída e erros.

    Parameters
    ----------
    cmd : list[str]
        O comando e os argumentos.
    env : dict[str, str]
        O ambiente.

    Returns
    -------
    tuple[int, str, str]
        Status, stdout e stderr.
    """
    proc = await asyncio.create_subprocess_exec(
        *cmd,
        env=env,
        stdout=asyncio.subprocess.PIPE,
        stderr=asyncio.subprocess.PIPE,
    )
    out, err = await proc.communicate()
    status = proc.returncode if proc.returncode is not None else -1
    return status, out.decode(), err.decode()


class CleanupImagesTest(unittest.TestCase):
    """Opções, erros de leitura do registro e falhas ao apagar."""

    @override
    def setUp(self) -> None:
        """Cria a pasta com os comandos de mentira."""
        folder = tempfile.mkdtemp(prefix="cleanup-images-")
        self.addCleanup(shutil.rmtree, folder, True)
        self.log = Path(folder) / "deleted"
        for name, body in (("gh", GH), ("docker", DOCKER)):
            path = Path(folder) / name
            path.write_text(body)
            path.chmod(0o755)
        self.path = f"{folder}:{os.environ['PATH']}"

    def run_script(self, *args: str, **env: str) -> tuple[int, str, str]:
        """Roda o script.

        Parameters
        ----------
        *args : str
            Argumentos do script.
        **env : str
            Variáveis de ambiente a mais.

        Returns
        -------
        tuple[int, str, str]
            Status, stdout e stderr.
        """
        full = {
            **os.environ,
            "PATH": self.path,
            "LOG": str(self.log),
            "CHILD_ERROR": "ghcr.io/x@sha256:child: not found",
            **env,
        }
        return asyncio.run(_spawn([str(SCRIPT), *args], full))

    def test_bad_arguments_exit_with_2(self) -> None:
        """Opção desconhecida ou nome inválido não apagam nada."""
        bad = (("--force",), ("--", "--delete"), ("a/b",), ("base-nope",))
        for args in bad:
            with self.subTest(args=args):
                self.assertEqual(self.run_script(*args)[0], 2)
        bad_age = self.run_script(MIN_AGE_MINUTES="-1")
        self.assertEqual(bad_age[0], 2)
        self.assertFalse(self.log.exists())

    def test_transient_error_deletes_nothing(self) -> None:
        """Só "não encontrado" é tolerado; outro erro não apaga nada."""
        status, _, _ = self.run_script(
            "--delete", "base-gcc", CHILD_ERROR="429 Too Many Requests"
        )
        self.assertEqual(status, 1)
        self.assertFalse(self.log.exists())

    def test_failed_delete_is_reported_and_the_rest_goes_on(self) -> None:
        """A versão que falha é nomeada e as outras, apagadas."""
        status, out, err = self.run_script("--delete", "base-gcc")
        self.assertEqual(status, 1)
        self.assertIn("failed to delete version 2", err)
        self.assertIn("deleted version 3", out)

    def test_signature_and_attestation_are_kept(self) -> None:
        """O objeto com `subject` mantido (referrer) não é apagado."""
        status, out, _ = self.run_script("--delete", "base-gcc")
        self.assertEqual(status, 1)
        self.assertNotIn("deleted version 4", out)
        self.assertIn("deleted version 3", out)

    def test_signature_tag_of_a_kept_digest_is_attached(self) -> None:
        """A tag sha256-<digest>.sig de um digest mantido é poupada."""
        keep = "sha256:" + "a" * 64
        lib = SCRIPT.with_name("cleanup-images-attached.sh")
        env = {**os.environ, "PATH": self.path, "CHILD_ERROR": "x: not found"}
        for tags, expected in (
            ("sha256-" + "a" * 64 + ".sig", 0),
            ("sha256-" + "b" * 64 + ".sig", 1),
            ("latest", 1),
        ):
            with self.subTest(tags=tags):
                call = f'is_attached i sha256:x "{tags}" {keep}'
                body = f"source {lib}; {call}"
                status, _, _ = asyncio.run(_spawn(["bash", "-c", body], env))
                self.assertEqual(status, expected)

    def test_previous_image_is_kept(self) -> None:
        """A versão com a tag `previous` (rollback) não é apagada."""
        status, out, _ = self.run_script("--delete", "base-gcc")
        self.assertEqual(status, 1)
        self.assertNotIn("deleted version 5", out)


if __name__ == "__main__":
    unittest.main()

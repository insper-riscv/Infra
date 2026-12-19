"""Testes de scripts/cleanup-images.sh com `gh` e `docker` de mentira."""

import os
import subprocess
import tempfile
import unittest
from pathlib import Path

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
"metadata":{"container":{"tags":[]}}}]'
"""

DOCKER = """#!/bin/bash
if [[ "$4" == *@sha256:top ]]; then
  echo '{"manifests":[{"digest":"sha256:child"}]}'
else
  echo "ERROR: $CHILD_ERROR" >&2
  exit 1
fi
"""


class CleanupImagesTest(unittest.TestCase):
    """Opções, erros de leitura do registro e falhas ao apagar."""

    def setUp(self) -> None:
        """Cria a pasta com os comandos de mentira."""
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.log = Path(folder.name) / "deleted"
        for name, body in (("gh", GH), ("docker", DOCKER)):
            path = Path(folder.name) / name
            path.write_text(body)
            path.chmod(0o755)
        self.path = f"{folder.name}:{os.environ['PATH']}"

    def run_script(
        self, *args: str, **env: str
    ) -> subprocess.CompletedProcess[str]:
        """Roda o script.

        Parameters
        ----------
        *args : str
            Argumentos do script.
        **env : str
            Variáveis de ambiente a mais.

        Returns
        -------
        subprocess.CompletedProcess[str]
            O resultado, com a saída em texto.
        """
        full = {
            **os.environ,
            "PATH": self.path,
            "LOG": str(self.log),
            "CHILD_ERROR": "ghcr.io/x@sha256:child: not found",
            **env,
        }
        return subprocess.run(
            [str(SCRIPT), *args],
            env=full,
            capture_output=True,
            text=True,
            check=False,
        )

    def test_bad_arguments_exit_with_2(self) -> None:
        """Opção desconhecida ou nome inválido não apagam nada."""
        for args in (("--force",), ("--", "--delete"), ("a/b",)):
            with self.subTest(args=args):
                self.assertEqual(self.run_script(*args).returncode, 2)
        bad_age = self.run_script(MIN_AGE_MINUTES="-1")
        self.assertEqual(bad_age.returncode, 2)
        self.assertFalse(self.log.exists())

    def test_transient_error_deletes_nothing(self) -> None:
        """Um erro que não é "não encontrado" deixa o pacote intocado."""
        result = self.run_script(
            "--delete", "base-gcc", CHILD_ERROR="429 Too Many Requests"
        )
        self.assertEqual(result.returncode, 1)
        self.assertFalse(self.log.exists())

    def test_failed_delete_is_reported_and_the_rest_goes_on(self) -> None:
        """A versão que falha é nomeada e as outras são apagadas."""
        result = self.run_script("--delete", "base-gcc")
        self.assertEqual(result.returncode, 1)
        self.assertIn("failed to delete version 2", result.stderr)
        self.assertIn("deleted version 3", result.stdout)


if __name__ == "__main__":
    unittest.main()

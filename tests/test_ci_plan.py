"""Testes offline da action ci-plan (plan-lib.sh e plan.sh).

`curl` e `gh` são de mentira, e o git roda num repositório temporário.
"""

import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path
from typing import override

ACTION = (
    Path(__file__).resolve().parents[1] / ".github" / "actions" / "ci-plan"
)
DIGEST = "sha256:" + "a" * 64

CURL = """#!/bin/bash
[[ "${FAKE_CURL_FAIL:-0}" != 1 ]] || exit 22
if [[ "$*" == *token?scope* ]]; then
  echo '{"token":"t"}'
else
  echo "Docker-Content-Digest: $FAKE_DIGEST"
fi
"""

GH = """#!/bin/bash
[[ "${FAKE_GH_FAIL:-0}" != 1 ]] || exit 1
echo "$FAKE_GH_OUT"
"""


def _run(
    cmd: list[str], env: dict[str, str], cwd: Path
) -> subprocess.CompletedProcess[str]:
    """Roda o comando e devolve o resultado.

    Parameters
    ----------
    cmd : list[str]
        O comando e os argumentos.
    env : dict[str, str]
        O ambiente.
    cwd : Path
        A pasta de trabalho.

    Returns
    -------
    subprocess.CompletedProcess[str]
        Status, stdout e stderr.
    """
    return subprocess.run(  # noqa: S603
        cmd, env=env, cwd=cwd, capture_output=True, text=True, check=False
    )


class CiPlanTest(unittest.TestCase):
    """Chave do gate, contagem de artefatos e decisão de pular."""

    @override
    def setUp(self) -> None:
        """Cria o repositório e os comandos de mentira."""
        self.folder = Path(tempfile.mkdtemp(prefix="ci-plan-"))
        self.addCleanup(shutil.rmtree, self.folder, True)
        self.repo = self.folder / "repo"
        self.repo.mkdir()
        bins = self.folder / "bin"
        bins.mkdir()
        for name, body in (("curl", CURL), ("gh", GH)):
            (bins / name).write_text(body, encoding="utf-8")
            (bins / name).chmod(0o755)
        self.env = {
            "PATH": f"{bins}:{os.environ['PATH']}",
            "HOME": str(self.folder),
            "GITHUB_REPOSITORY": "Org/Repo",
            "GITHUB_REPOSITORY_OWNER": "Org",
            "GITHUB_OUTPUT": str(self.folder / "out"),
            "FAKE_DIGEST": DIGEST,
            "FAKE_GH_OUT": "1",
        }
        self.git("init", "-q")
        self.write("src/a.txt", "a")
        self.write("docs/b.md", "b")
        self.git("add", ".")

    def git(self, *args: str) -> None:
        """Roda o git no repositório temporário.

        Parameters
        ----------
        *args : str
            Argumentos do git.
        """
        _run(["git", *args], self.env, self.repo)

    def write(self, name: str, text: str) -> None:
        """Escreve um arquivo do repositório.

        Parameters
        ----------
        name : str
            Caminho relativo.
        text : str
            Conteúdo.
        """
        path = self.repo / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")

    def lib(self, body: str, **env: str) -> str:
        """Roda um trecho com a plan-lib.sh carregada.

        Parameters
        ----------
        body : str
            O trecho de bash.
        **env : str
            Variáveis de ambiente a mais.

        Returns
        -------
        str
            O stdout sem a quebra de linha final.
        """
        script = f'owner=org; source "{ACTION}/plan-lib.sh"; {body}'
        done = _run(["bash", "-c", script], {**self.env, **env}, self.repo)
        self.assertEqual(done.returncode, 0, done.stderr)
        return done.stdout.strip()

    def key(self, tokens: str, digest: str = DIGEST) -> str:
        """Calcula a chave do gate `g` na imagem `ci-vhdl`.

        Parameters
        ----------
        tokens : str
            Os tokens do gate.
        digest : str
            O digest da imagem.

        Returns
        -------
        str
            A chave.
        """
        return self.lib(f"gate_key g ci-vhdl '{digest}' '{tokens}'")

    def test_resolve_digest(self) -> None:
        """Lê o digest do cabeçalho e falha quando a rede falha."""
        cmd = "resolve_digest ci-vhdl || echo none"
        self.assertEqual(self.lib("resolve_digest ci-vhdl"), DIGEST)
        self.assertEqual(self.lib(cmd, FAKE_CURL_FAIL="1"), "none")
        self.assertEqual(self.lib(cmd, FAKE_DIGEST="x"), "none")

    def test_gate_key_follows_inputs(self) -> None:
        """A chave muda com digest e conteúdo, não com o excluído."""
        base = self.key("src/** !docs/**")
        self.assertEqual(base, self.key("src/** !docs/**"))
        self.assertNotEqual(base, self.key("src/** !docs/**", "sha256:b"))
        self.write("docs/b.md", "outra")
        self.git("add", ".")
        self.assertEqual(base, self.key("src/** !docs/**"))
        self.write("src/a.txt", "outra")
        self.git("add", ".")
        self.assertNotEqual(base, self.key("src/** !docs/**"))

    def test_count_passes(self) -> None:
        """Conta o que a API devolve; erro ou lixo vira 0."""
        self.assertEqual(self.lib("count_passes x", FAKE_GH_OUT="3"), "3")
        self.assertEqual(self.lib("count_passes x", FAKE_GH_FAIL="1"), "0")
        self.assertEqual(self.lib("count_passes x", FAKE_GH_OUT="abc"), "0")

    def plan(self, gates: str, **env: str) -> tuple[int, dict[str, str]]:
        """Roda plan.sh e devolve o status e o skip de cada gate.

        Parameters
        ----------
        gates : str
            Valor de GATES.
        **env : str
            Variáveis de ambiente a mais.

        Returns
        -------
        tuple[int, dict[str, str]]
            Status e o `skip` de cada gate.
        """
        full = {**self.env, "GATES": gates, **env}
        done = _run(["bash", str(ACTION / "plan.sh")], full, self.repo)
        out = Path(self.env["GITHUB_OUTPUT"])
        if not out.exists():
            return done.returncode, {}
        text = out.read_text(encoding="utf-8")
        lines = dict(line.split("=", 1) for line in text.splitlines())
        out.unlink()
        found: dict[str, dict[str, str]] = json.loads(lines["gates"])
        return done.returncode, {k: v["skip"] for k, v in found.items()}

    def test_skip_decision(self) -> None:
        """Pula só com digest e artefato; agendado e debug não pulam."""
        gates = "g | ci-vhdl | src/**"
        self.assertEqual(self.plan(gates)[1]["g"], "true")
        for env in (
            {"FAKE_GH_OUT": "0"},
            {"FAKE_CURL_FAIL": "1"},
            {"GITHUB_EVENT_NAME": "schedule"},
            {"RUNNER_DEBUG": "1"},
        ):
            with self.subTest(env=env):
                self.assertEqual(self.plan(gates, **env)[1]["g"], "false")

    def test_unknown_image_fails(self) -> None:
        """Uma imagem fora da lista de CI reprova o job."""
        status, _ = self.plan("g | ci-nope | src/**")
        self.assertEqual(status, 1)


if __name__ == "__main__":
    unittest.main()

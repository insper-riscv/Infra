"""Confere que o ``.dockerignore`` libera o que as receitas copiam.

O ``.dockerignore`` exclui tudo e libera arquivo por arquivo, então um
``COPY`` de um arquivo que ele não libera só falha no build da imagem.
Roda com ``uv run pytest tests``.
"""

from __future__ import annotations

import unittest
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parent.parent


def copied_sources(dockerfile: Path) -> list[str]:
    """Lista os arquivos do contexto que um Dockerfile copia.

    Parameters
    ----------
    dockerfile : Path
        A receita.

    Returns
    -------
    list[str]
        As origens de ``COPY`` e ``ADD`` que vêm do contexto do build,
        sem as de outro estágio (``--from``).
    """
    text = dockerfile.read_text().replace("\\\n", " ")
    sources: list[str] = []
    for line in text.splitlines():
        words = line.split()
        if not words or words[0] not in ("COPY", "ADD"):
            continue
        if any(w.startswith("--from=") for w in words):
            continue
        sources += [w for w in words[1:-1] if not w.startswith("--")]
    return sources


def allowed(path: str) -> bool:
    """Diz se o ``.dockerignore`` libera o caminho.

    Parameters
    ----------
    path : str
        Caminho relativo à raiz.

    Returns
    -------
    bool
        Se entra no contexto.
    """
    keep = True
    for rule in (ROOT / ".dockerignore").read_text().splitlines():
        if not rule or rule.startswith("#"):
            continue
        negated = rule.startswith("!")
        pattern = rule.removeprefix("!")
        parts = PurePosixPath(path).parts
        prefixes = ["/".join(parts[: end + 1]) for end in range(len(parts))]
        if any(PurePosixPath(p).full_match(pattern) for p in prefixes):
            keep = negated
    return keep


class DockerignoreTest(unittest.TestCase):
    """O contexto do build tem o que as receitas copiam."""

    def test_every_copied_file_is_allowed_and_exists(self) -> None:
        """Cada origem existe no repositório e passa pelo filtro."""
        recipes = sorted(ROOT.glob("docker/**/Dockerfile"))
        self.assertTrue(recipes)
        for recipe in recipes:
            for source in copied_sources(recipe):
                with self.subTest(recipe=recipe.parent.name, source=source):
                    found = list(ROOT.glob(source))
                    self.assertTrue(found, "missing")
                    for path in found:
                        relative = path.relative_to(ROOT).as_posix()
                        self.assertTrue(allowed(relative), "ignored")


if __name__ == "__main__":
    unittest.main()

"""Testes de ``check_version_bump.py``, a regra da acao version-bump.

Cada teste monta um repositorio com a biblioteca ``dulwich`` (uma base e
um HEAD), roda o ``main`` do script dentro dele e confere a saida e o
codigo de saida. Rodam com ``uv run pytest tests``.
"""

from __future__ import annotations

import contextlib
import importlib.util
import io
import shutil
import sys
import tempfile
import unittest
from dataclasses import dataclass
from pathlib import Path
from types import ModuleType
from typing import override
from unittest import mock

from dulwich.objects import Blob, Commit, ObjectID, Tree
from dulwich.refs import Ref
from dulwich.repo import Repo

SCRIPT = (
    Path(__file__).resolve().parent.parent
    / ".github"
    / "actions"
    / "version-bump"
    / "check_version_bump.py"
)
EXEMPT = "docs/**\n**/*.md\nLICENSE\nAUTHORS*\nCITATION.cff\n.github/**"
GITLINK = 0o160000
SHA = ObjectID(b"1234567890123456789012345678901234567890")
OTHER_SHA = ObjectID(b"abcdefabcdefabcdefabcdefabcdefabcdefabcd")
MAIN = Ref(b"refs/heads/main")
PR = Ref(b"refs/heads/pr")
HEAD = Ref(b"HEAD")
MERGE = Ref(b"refs/heads/merge")
ORIGIN_MAIN = Ref(b"refs/remotes/origin/main")


def load_script() -> ModuleType:
    """Carrega o script como modulo, sem rodar o ``main``."""
    spec = importlib.util.spec_from_file_location("check_version_bump", SCRIPT)
    if spec is None or spec.loader is None:
        raise ImportError(str(SCRIPT))
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


def pyproject(version: str) -> str:
    """Escreve o ``pyproject.toml`` de um projeto na versao dada."""
    return f'[project]\nname = "demo-pkg"\nversion = "{version}"\n'


def lock(version: str) -> str:
    """Escreve o ``uv.lock`` com o projeto e outro pacote."""
    return (
        'version = 1\n[[package]]\nname = "Demo_Pkg"\n'
        f'version = "{version}"\n[[package]]\nname = "other"\n'
        'version = "9.9.9"\n'
    )


@dataclass(frozen=True)
class Gitlink:
    """Ponteiro de submodulo (modo 160000) para um commit."""

    sha: ObjectID


Files = dict[str, "str | Gitlink"]
type Node = dict[str, Node | str | Gitlink]


def node_new() -> Node:
    """Cria uma pasta vazia."""
    return {}


def write_tree(repo: Repo, files: Files) -> ObjectID:
    """Grava a arvore de um conjunto de arquivos e devolve o id dela."""
    root = node_new()
    for path, content in files.items():
        node = root
        *folders, name = path.split("/")
        for folder in folders:
            inner = node.get(folder)
            if not isinstance(inner, dict):
                inner = node_new()
                node[folder] = inner
            node = inner
        node[name] = content
    return build_tree(repo, root)


def build_tree(repo: Repo, node: Node) -> ObjectID:
    """Grava uma pasta, e as que ela contem, no repositorio."""
    tree = Tree()
    for name, child in node.items():
        if isinstance(child, dict):
            tree.add(name.encode(), 0o040000, build_tree(repo, child))
        elif isinstance(child, Gitlink):
            tree.add(name.encode(), GITLINK, child.sha)
        else:
            blob = Blob.from_string(child.encode())
            repo.object_store.add_object(blob)
            tree.add(name.encode(), 0o100644, blob.id)
    repo.object_store.add_object(tree)
    return tree.id


def commit(repo: Repo, files: Files, parents: list[ObjectID]) -> ObjectID:
    """Grava um commit com os arquivos e os pais dados."""
    made = Commit()
    made.tree = write_tree(repo, files)
    made.parents = parents
    made.author = made.committer = b"t <t@t>"
    made.author_time = made.commit_time = 0
    made.author_timezone = made.commit_timezone = 0
    made.encoding = b"UTF-8"
    made.message = b"m"
    repo.object_store.add_object(made)
    return made.id


def run_script(
    folder: Path, base: str, exempt: str = EXEMPT
) -> tuple[int | str | None, str]:
    """Roda o ``main`` na pasta e devolve o codigo e a saida."""
    module = load_script()
    argv = ["check_version_bump.py", "--base", base, "--exempt", exempt]
    out = io.StringIO()
    with (
        contextlib.chdir(folder),
        mock.patch.object(sys, "argv", argv),
        contextlib.redirect_stdout(out),
    ):
        try:
            code = module.main()
        except SystemExit as stop:
            code = stop.code
    return code, out.getvalue()


class RepoCase(unittest.TestCase):
    """Base dos testes: uma pasta temporaria com um repositorio."""

    @override
    def setUp(self) -> None:
        """Cria a pasta e o repositorio vazio."""
        self.folder = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.folder)
        self.repo = Repo.init(self.folder)

    def run_pr(
        self, base: Files, head: Files, exempt: str = EXEMPT
    ) -> tuple[int | str | None, str]:
        """Grava a base (``main``) e o HEAD (``pr``) e roda o script."""
        first = commit(self.repo, base, [])
        self.repo.refs[MAIN] = first
        second = commit(self.repo, head, [first])
        self.repo.refs[PR] = second
        self.repo.refs.set_symbolic_ref(HEAD, PR)
        return run_script(self.folder, "main", exempt)


def project(version: str, **extra: str | Gitlink) -> Files:
    """Arquivos de um projeto na versao dada, mais os extras."""
    return {
        "pyproject.toml": pyproject(version),
        "uv.lock": lock(version),
        "src/a.py": "a",
        "docs/x.md": "x",
        **extra,
    }


class NoVersionTest(RepoCase):
    """Casos em que o script nao exige versao."""

    def test_base_without_pyproject(self) -> None:
        """A base sem pyproject.toml nao tem versao a exigir."""
        code, out = self.run_pr({"a.py": "a"}, {"a.py": "b"})
        self.assertEqual(code, 0)
        self.assertEqual(
            out,
            "::notice::The base has no pyproject.toml: no version to "
            "require.\n",
        )

    def test_only_exempt_paths(self) -> None:
        """Documentacao, licenca e CI isentos nao pedem bump."""
        head = project(
            "1.2.3",
            **{"docs/new.md": "n", ".github/w.yml": "w", "LICENSE": "l"},
            **{"AUTHORS.en": "a", "CITATION.cff": "c"},
        )
        code, out = self.run_pr(project("1.2.3"), head)
        self.assertEqual(code, 0)
        self.assertIn("Only submodule pointers and exempt paths", out)

    def test_only_a_submodule_pointer(self) -> None:
        """Um ponteiro de submodulo novo ou movido nao pede bump."""
        base = project("1.2.3", **{"sub/mod": Gitlink(SHA)})
        head = project("1.2.3", **{"sub/mod": Gitlink(OTHER_SHA)})
        code, out = self.run_pr(base, head)
        self.assertEqual(code, 0)
        self.assertIn("no bump required", out)

    def test_new_submodule_pointer(self) -> None:
        """Um submodulo que aparece pela primeira vez e so ponteiro."""
        head = project("1.2.3", **{"sub/mod": Gitlink(SHA)})
        code, out = self.run_pr(project("1.2.3"), head)
        self.assertEqual((code, "no bump required" in out), (0, True))

    def test_unknown_base(self) -> None:
        """Uma base que nao existe cai no aviso, como o git fazia."""
        first = commit(self.repo, project("1.2.3"), [])
        self.repo.refs[PR] = first
        self.repo.refs.set_symbolic_ref(HEAD, PR)
        code, out = run_script(self.folder, "origin/nowhere")
        self.assertEqual((code, "no pyproject.toml" in out), (0, True))

    def test_not_a_repository(self) -> None:
        """Fora de um repositorio o script tambem so avisa."""
        with tempfile.TemporaryDirectory() as bare:
            code, out = run_script(Path(bare), "main")
        self.assertEqual((code, "no pyproject.toml" in out), (0, True))


class BumpTest(RepoCase):
    """Comparacao da versao do pyproject.toml e do uv.lock."""

    def bump(self, version: str) -> tuple[int | str | None, str]:
        """Muda um arquivo do codigo e a versao, e roda o script."""
        head = project(version)
        head["src/a.py"] = "changed"
        return self.run_pr(project("1.2.3"), head)

    def test_patch_minor_major(self) -> None:
        """Subir o patch, o minor ou o major passa."""
        for version in ("1.2.4", "1.3.0", "2.0.0"):
            with self.subTest(version=version):
                self.setUp()
                code, out = self.bump(version)
                self.assertEqual(code, 0)
                self.assertEqual(
                    out,
                    f"Version 1.2.3 -> {version} in pyproject.toml and "
                    "uv.lock.\n",
                )

    def test_numeric_comparison(self) -> None:
        """1.10.0 e maior que 1.2.3, e nao menor como no texto."""
        code, _ = self.bump("1.10.0")
        self.assertEqual(code, 0)

    def test_equal_or_lower(self) -> None:
        """A mesma versao ou uma menor falha com a mensagem do uv."""
        wanted = {
            "1.2.3": "1 changed path(s) ask for a bump, for example src/a.py.",
            "1.2.2": "3 changed path(s) ask for a bump, for example "
            "pyproject.toml.",
            "0.9.9": "3 changed path(s) ask for a bump, for example "
            "pyproject.toml.",
        }
        for version, first in wanted.items():
            with self.subTest(version=version):
                self.setUp()
                code, out = self.bump(version)
                self.assertEqual(code, 1)
                self.assertEqual(
                    out,
                    f"{first}\n"
                    f"::error::pyproject.toml version {version} is not "
                    "greater than 1.2.3 of main. Run `uv version --bump "
                    "patch` (or minor/major).\n",
                )

    def test_lock_diverges(self) -> None:
        """O uv.lock com outra versao falha."""
        head = project("1.2.4")
        head["uv.lock"] = lock("1.2.3")
        code, out = self.run_pr(project("1.2.3"), head)
        self.assertEqual(code, 1)
        self.assertIn(
            "::error::uv.lock holds 1.2.3 for demo-pkg, not 1.2.4. "
            "Run `uv lock`.",
            out,
        )

    def test_lock_missing(self) -> None:
        """Sem uv.lock no HEAD falha."""
        head = project("1.2.4")
        del head["uv.lock"]
        code, out = self.run_pr(project("1.2.3"), head)
        self.assertEqual(code, 1)
        self.assertIn("::error::uv.lock is missing.", out)

    def test_lock_without_the_project(self) -> None:
        """Um uv.lock sem o projeto conta como versao ausente."""
        head = project("1.2.4")
        head["uv.lock"] = 'version = 1\n[[package]]\nname = "other"\n'
        code, out = self.run_pr(project("1.2.3"), head)
        self.assertEqual(code, 1)
        self.assertIn("uv.lock holds None for demo-pkg", out)

    def test_pyproject_removed(self) -> None:
        """Remover o pyproject.toml encerra com a mensagem."""
        head = project("1.2.3")
        del head["pyproject.toml"]
        head["src/a.py"] = "changed"
        code, _ = self.run_pr(project("1.2.3"), head)
        self.assertEqual(code, "::error::pyproject.toml was removed.")

    def test_version_not_x_y_z(self) -> None:
        """Uma versao que nao e x.y.z encerra com a mensagem."""
        head = project("1.2.4")
        head["pyproject.toml"] = pyproject("abc")
        code, _ = self.run_pr(project("1.2.3"), head)
        self.assertEqual(code, "::error::The version 'abc' is not x.y.z.")


class PathsTest(RepoCase):
    """Quais caminhos alterados pedem bump."""

    def paths(self, head: Files, exempt: str = EXEMPT) -> str:
        """Roda com a base de 1.2.3 e devolve a primeira linha."""
        _, out = self.run_pr(project("1.2.3"), head, exempt)
        return out.splitlines()[0]

    def test_rename_counts_both_paths(self) -> None:
        """Renomear conta o caminho antigo e o novo (sem ``-M``)."""
        head = project("1.2.3")
        del head["src/a.py"]
        head["src/b.py"] = "a"
        first = self.paths(head)
        self.assertEqual(
            first,
            "2 changed path(s) ask for a bump, for example src/a.py.",
        )

    def test_rename_into_an_exempt_folder(self) -> None:
        """So o caminho antigo, fora da isencao, pede o bump."""
        head = project("1.2.3")
        del head["src/a.py"]
        head["docs/a.py"] = "a"
        self.assertEqual(
            self.paths(head),
            "1 changed path(s) ask for a bump, for example src/a.py.",
        )

    def test_pointer_plus_source(self) -> None:
        """O ponteiro de submodulo nao entra na conta."""
        head = project("1.2.3", **{"sub/mod": Gitlink(SHA)})
        head["src/a.py"] = "changed"
        self.assertEqual(
            self.paths(head),
            "1 changed path(s) ask for a bump, for example src/a.py.",
        )

    def test_order_of_the_paths(self) -> None:
        """O primeiro caminho citado e o primeiro na ordem do git."""
        head = project("1.2.3", **{"a.b": "1", "a/x": "1", "Z/q": "1"})
        self.assertEqual(
            self.paths(head),
            "3 changed path(s) ask for a bump, for example Z/q.",
        )

    def test_custom_exempt_globs(self) -> None:
        """``**`` atravessa pastas e ``*`` nao atravessa a barra."""
        head = project("1.2.3", **{"src/deep/er/x.py": "1"})
        head["src/a.py"] = "changed"
        _, out = self.run_pr(project("1.2.3"), head, "src/**")
        self.assertIn("no bump required", out)
        _, out = self.run_pr(project("1.2.3"), head, "*.py")
        self.assertIn("2 changed path(s)", out)


class RevisionTest(RepoCase):
    """Revisoes aceitas como base, e merges."""

    def test_base_as_parent_of_head(self) -> None:
        """``HEAD~1`` e ``HEAD^`` sao a base."""
        first = commit(self.repo, project("1.2.3"), [])
        head = project("1.2.3")
        head["src/a.py"] = "changed"
        second = commit(self.repo, head, [first])
        self.repo.refs[PR] = second
        self.repo.refs.set_symbolic_ref(HEAD, PR)
        for base in ("HEAD~1", "HEAD^", "HEAD^1", "HEAD~"):
            with self.subTest(base=base):
                code, out = run_script(self.folder, base)
                self.assertEqual(code, 1)
                self.assertIn(f"of {base}.", out)

    def test_merge_commit_head(self) -> None:
        """O HEAD de um merge e comparado a base como arvore."""
        base = commit(self.repo, project("1.2.3"), [])
        self.repo.refs[ORIGIN_MAIN] = base
        side = project("1.2.3")
        side["docs/x.md"] = "doc change"
        pr = commit(self.repo, side, [base])
        merged = project("1.2.3")
        merged["docs/x.md"] = "doc change"
        merged["src/m.py"] = "from main"
        main = commit(self.repo, merged, [base])
        self.repo.refs[ORIGIN_MAIN] = main
        head = commit(self.repo, merged, [main, pr])
        self.repo.refs[MERGE] = head
        self.repo.refs.set_symbolic_ref(HEAD, MERGE)
        code, out = run_script(self.folder, "origin/main")
        self.assertEqual((code, "no bump required" in out), (0, True))


class PointerAndSuffixTest(RepoCase):
    """Troca entre submodulo e arquivo, e versoes com sufixo."""

    def test_submodule_replaced_by_a_file_needs_a_bump(self) -> None:
        """A troca nos dois sentidos nao e "so ponteiro"."""
        for before, after in ((Gitlink(SHA), "a"), ("a", Gitlink(SHA))):
            with self.subTest(before=before):
                self.setUp()
                code, _ = self.run_pr(
                    project("1.2.3", dep=before), project("1.2.3", dep=after)
                )
                self.assertNotEqual(code, 0)

    def test_suffix_is_not_a_version(self) -> None:
        """``x.y.z`` seguido de qualquer coisa e recusado."""
        for version in ("1.2.4-rc1", "1.2.4foo"):
            with self.subTest(version=version):
                self.setUp()
                code, _ = self.run_pr(project("1.2.3"), project(version))
                self.assertIn("is not x.y.z", str(code))

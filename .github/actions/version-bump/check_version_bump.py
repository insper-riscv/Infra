"""Exige o bump de versao de um pull request que muda o repositorio.

Compara o checkout atual (HEAD, o merge do PR) com a ponta da base. O
PR passa quando:

1. todo caminho alterado e ponteiro de submodulo (modo 160000) ou casa
   com um dos globs isentos (documentacao, licenca, CI); ou
2. a versao de ``pyproject.toml`` e maior que a da base e a entrada do
   proprio projeto em ``uv.lock`` traz essa mesma versao.

Repositorio sem ``pyproject.toml`` na base nao tem versao a exigir.

O repositorio e lido com a biblioteca ``dulwich``, sem chamar o ``git``.
"""

# /// script
# requires-python = ">=3.14"
# dependencies = ["dulwich"]
# ///

from __future__ import annotations

import argparse
import re
import sys
import tomllib
from dataclasses import dataclass

from dulwich.diff_tree import tree_changes
from dulwich.errors import NotGitRepository
from dulwich.objects import Blob, Commit, Tree
from dulwich.objectspec import parse_commit
from dulwich.repo import Repo

GITLINK = 0o160000
VERSION = re.compile(r"(\d+)\.(\d+)\.(\d+)")


@dataclass(frozen=True)
class Snapshot:
    """Arvore de um commit, com o repositorio de onde ela vem."""

    repo: Repo
    tree: Tree

    def show(self, path: str) -> str | None:
        """Conteudo de um arquivo no commit, ou None se nao existir.

        Parameters
        ----------
        path : str
            Caminho relativo à raiz.

        Returns
        -------
        str or None
            O texto do arquivo.
        """
        try:
            _, sha = self.tree.lookup_path(
                self.repo.object_store.__getitem__, path.encode()
            )
            blob = self.repo.object_store[sha]
        except KeyError:
            return None
        return blob.data.decode() if isinstance(blob, Blob) else None


def parent_of(repo: Repo, commit: Commit, index: int) -> Commit:
    """Pai de um commit pelo numero de ordem (0 e o primeiro).

    Parameters
    ----------
    repo : Repo
        O repositório.
    commit : Commit
        O commit.
    index : int
        Número do pai.

    Returns
    -------
    Commit
        O pai.
    """
    parent = repo.object_store[commit.parents[index]]
    if not isinstance(parent, Commit):
        raise KeyError(commit.parents[index])
    return parent


def commit_of(repo: Repo, ref: str) -> Commit:
    """Commit de uma revisao, com os sufixos ``~N`` e ``^N`` do git.

    Parameters
    ----------
    repo : Repo
        O repositório.
    ref : str
        A revisão.

    Returns
    -------
    Commit
        O commit da revisão.
    """
    cut = re.search(r"[~^]", ref)
    commit = parse_commit(repo, ref if cut is None else ref[: cut.start()])
    steps = "" if cut is None else ref[cut.start() :]
    for sign, digits in re.findall(r"([~^])(\d*)", steps):
        number = int(digits or 1)
        if sign == "~":
            for _ in range(number):
                commit = parent_of(repo, commit, 0)
        elif number:
            commit = parent_of(repo, commit, number - 1)
    return commit


def snapshot(ref: str) -> Snapshot | None:
    """Arvore do commit de uma revisao, ou None se nao existir.

    Parameters
    ----------
    ref : str
        A revisão.

    Returns
    -------
    Snapshot or None
        A árvore do commit.
    """
    try:
        repo = Repo.discover(".")
        tree = repo.object_store[commit_of(repo, ref).tree]
    except NotGitRepository, KeyError, ValueError, IndexError:
        return None
    return Snapshot(repo, tree) if isinstance(tree, Tree) else None


def glob_regex(pattern: str) -> re.Pattern[str]:
    """Traduz um glob com ``**`` (qualquer profundidade) e ``*``.

    Parameters
    ----------
    pattern : str
        O glob.

    Returns
    -------
    re.Pattern[str]
        A expressão equivalente.
    """
    out, i = "", 0
    while i < len(pattern):
        if pattern.startswith("**/", i):
            out += "(?:.*/)?"
            i += 3
        elif pattern.startswith("**", i):
            out += ".*"
            i += 2
        elif pattern[i] == "*":
            out += "[^/]*"
            i += 1
        else:
            out += re.escape(pattern[i])
            i += 1
    return re.compile(out + r"\Z")


def changed(base: Snapshot, head: Snapshot) -> list[tuple[str, bool]]:
    """Caminhos que o HEAD muda na base, e se sao ponteiros.

    Parameters
    ----------
    base : Snapshot
        A ponta da base.
    head : Snapshot
        O HEAD.

    Returns
    -------
    list[tuple[str, bool]]
        Caminho e se é só ponteiro.
    """
    pointers: dict[bytes, bool] = {}
    for change in tree_changes(
        base.repo.object_store, base.tree.id, head.tree.id
    ):
        for entry in (change.old, change.new):
            if entry is not None:
                is_pointer = entry.mode == GITLINK
                # ponteiro so quando toda entrada do caminho e gitlink
                pointers[entry.path] = (
                    pointers.get(entry.path, True) and is_pointer
                )
    return [(path.decode(), pointers[path]) for path in sorted(pointers)]


def version_of(text: str) -> tuple[str, str]:
    """Nome e versao do projeto em um pyproject.toml.

    Parameters
    ----------
    text : str
        Conteúdo do pyproject.toml.

    Returns
    -------
    tuple[str, str]
        Nome e versão.
    """
    project = tomllib.loads(text)["project"]
    return str(project["name"]), str(project["version"])


def triple(version: str) -> tuple[int, int, int]:
    """Os tres numeros da versao x.y.z.

    Parameters
    ----------
    version : str
        A versão.

    Returns
    -------
    tuple[int, int, int]
        Os três números.
    """
    found = VERSION.fullmatch(version)
    if not found:
        sys.exit(f"::error::The version '{version}' is not x.y.z.")
    major, minor, patch = found.groups()
    return int(major), int(minor), int(patch)


def lock_version(lock: str, name: str) -> str | None:
    """Versao do proprio projeto dentro do uv.lock.

    Parameters
    ----------
    lock : str
        Conteúdo do uv.lock.
    name : str
        Nome do projeto.

    Returns
    -------
    str or None
        A versão no lock.
    """
    norm = re.sub(r"[-_.]+", "-", name).lower()
    packages: list[dict[str, object]] = tomllib.loads(lock).get("package", [])
    for package in packages:
        package_name = str(package["name"])
        if re.sub(r"[-_.]+", "-", package_name).lower() == norm:
            version = package.get("version")
            return None if version is None else str(version)
    return None


def required_paths(
    base: Snapshot, head: Snapshot, exempt_globs: str
) -> list[str]:
    """Caminhos alterados que nao sao ponteiro nem glob isento.

    Parameters
    ----------
    base : Snapshot
        A ponta da base.
    head : Snapshot
        O HEAD.
    exempt_globs : str
        Um glob por linha.

    Returns
    -------
    list[str]
        Os caminhos que pedem bump.
    """
    exempt = [
        glob_regex(p.strip()) for p in exempt_globs.splitlines() if p.strip()
    ]
    return [
        path
        for path, pointer in changed(base, head)
        if not pointer and not any(rx.match(path) for rx in exempt)
    ]


def bump_errors(base_ref: str, base_toml: str, head: Snapshot) -> list[str]:
    """Erros de versao do HEAD em relacao a base; vazio quando subiu.

    Parameters
    ----------
    base_ref : str
        Nome da base.
    base_toml : str
        pyproject.toml da base.
    head : Snapshot
        O HEAD.

    Returns
    -------
    list[str]
        As mensagens de erro.
    """
    head_toml = head.show("pyproject.toml")
    if head_toml is None:
        sys.exit("::error::pyproject.toml was removed.")
    name, new = version_of(head_toml)
    old = version_of(base_toml)[1]
    errors: list[str] = []
    if triple(new) <= triple(old):
        errors.append(
            f"pyproject.toml version {new} is not greater than {old} of "
            f"{base_ref}. Run `uv version --bump patch` (or minor/major)."
        )
    lock = head.show("uv.lock")
    if lock is None:
        errors.append("uv.lock is missing.")
    elif lock_version(lock, name) != new:
        errors.append(
            f"uv.lock holds {lock_version(lock, name)} for {name}, "
            f"not {new}. Run `uv lock`."
        )
    return errors


def main() -> int:
    """Aplica a regra e devolve o codigo de saida.

    Returns
    -------
    int
        O código de saída.
    """
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", default="origin/main")
    parser.add_argument("--exempt", default="")
    args = parser.parse_args()
    base_ref = str(args.base)

    base = snapshot(base_ref)
    base_toml = None if base is None else base.show("pyproject.toml")
    if base is None or base_toml is None:
        print(
            "::notice::The base has no pyproject.toml: no version to require."
        )
        return 0

    head = snapshot("HEAD")
    if head is None:
        sys.exit("::error::HEAD is not a commit.")

    required = required_paths(base, head, str(args.exempt))
    if not required:
        print(
            "::notice::Only submodule pointers and exempt paths changed: "
            "no bump required."
        )
        return 0

    errors = bump_errors(base_ref, base_toml, head)
    if errors:
        print(
            f"{len(required)} changed path(s) ask for a bump, "
            f"for example {required[0]}."
        )
        for error in errors:
            print(f"::error::{error}")
        return 1
    new = version_of(head.show("pyproject.toml") or "")[1]
    old = version_of(base_toml)[1]
    print(f"Version {old} -> {new} in pyproject.toml and uv.lock.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

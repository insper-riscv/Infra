"""Contexto compartilhado pelos estágios de geração das bibliotecas."""

import os
from dataclasses import dataclass, field
from pathlib import Path

TUPLE = "riscv32-unknown-elf"
DEFAULT_PREFIX = "/opt/riscv-foundation/riscv32-elf"
USAGE_STATUS = 2
RV32 = 32
RV64 = 64


def cmodel_of(width: int) -> str:
    """Devolve o modelo de código da largura.

    Parameters
    ----------
    width : int
        A largura, 32 ou 64.

    Returns
    -------
    str
        medlow em RV32 e medany em RV64.
    """
    return "medany" if width == RV64 else "medlow"


class LibsError(Exception):
    """Falha de um estágio, com o status de saída do programa."""

    def __init__(self, message: str, status: int = 1) -> None:
        """Guarda a mensagem e o status de saída.

        Parameters
        ----------
        message : str
            O que deu errado.
        status : int, optional
            O status de saída, por padrão 1 (2 é uso errado).
        """
        super().__init__(message)
        self.status = status


@dataclass
class Context:
    """O GCC instalado, a pasta de trabalho e o ambiente dos comandos.

    Os campos ``src`` e ``work`` são o fonte do GCC e a pasta
    temporária; ``threads`` é o ``-j`` de cada ``make`` e ``cmodel`` o
    modelo de código da largura. O ambiente é o que os wrappers leem
    (``LIBS_THREADS``, ``CXX_SYNTH_LINE`` e outras).
    """

    prefix: Path
    src: Path
    work: Path
    threads: int
    cmodel: str = "medlow"
    env: dict[str, str] = field(default_factory=lambda: dict(os.environ))

    @property
    def tool(self) -> str:
        """O prefixo das ferramentas do alvo, sem o ``-gcc``."""
        return f"{self.prefix}/bin/{TUPLE}"


@dataclass(frozen=True)
class Variant:
    """A variante de biblioteca e o fonte da picolibc e do GCC."""

    march: str
    mabi: str
    width: int
    libs_src: Path

    @property
    def cmodel(self) -> str:
        """O modelo de código: medlow em RV32 e medany em RV64."""
        return cmodel_of(self.width)


def rooted(base: Path, absolute: Path) -> Path:
    """Põe um caminho absoluto sob ``base`` (o que o DESTDIR faz).

    Parameters
    ----------
    base : Path
        A raiz.
    absolute : Path
        O caminho absoluto.

    Returns
    -------
    Path
        ``base`` seguido de ``absolute`` sem a barra inicial.
    """
    return base / str(absolute).lstrip("/")

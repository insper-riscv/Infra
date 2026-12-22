"""Execução de comandos com log, em grupos de processos próprios."""

import asyncio
import contextlib
import os
import shutil
import signal
import sys
from collections.abc import Coroutine, Mapping, Sequence
from pathlib import Path
from typing import Any

from libs_build.context import LibsError

Command = Sequence[str | Path]


class Runner:
    """Roda comandos e sabe parar todos os que ainda estão rodando.

    Cada comando tem um grupo de processos próprio, então parar um
    para também o ``make`` e os compiladores sob ele.
    """

    def __init__(self) -> None:
        """Começa sem nenhum comando em execução."""
        self._procs: set[asyncio.subprocess.Process] = set()
        self._stopped = False

    async def run(
        self,
        cmd: Command,
        cwd: Path,
        env: Mapping[str, str],
        log: Path | None = None,
    ) -> int:
        """Roda um comando e espera o fim.

        Parameters
        ----------
        cmd : Command
            O comando e os argumentos.
        cwd : Path
            A pasta de trabalho.
        env : Mapping[str, str]
            O ambiente completo do comando.
        log : Path or None, optional
            Arquivo que recebe stdout e stderr (acrescenta); sem ele o
            comando usa as saídas do programa.

        Returns
        -------
        int
            O status do comando, ou 1 se a execução foi parada.
        """
        if self._stopped:
            return 1
        with contextlib.ExitStack() as stack:
            sink = stack.enter_context(log.open("ab")) if log else None
            proc = await asyncio.create_subprocess_exec(
                *map(str, cmd),
                cwd=cwd,
                env=dict(env),
                stdout=sink,
                stderr=asyncio.subprocess.STDOUT if sink else None,
                start_new_session=True,
            )
            self._procs.add(proc)
            try:
                return await proc.wait()
            finally:
                self._procs.discard(proc)

    async def run_all(
        self,
        cmds: Sequence[Command],
        cwd: Path,
        env: Mapping[str, str],
        log: Path | None = None,
    ) -> int:
        """Roda os comandos em sequência até o primeiro que falha.

        Parameters
        ----------
        cmds : Sequence[Command]
            Os comandos, na ordem.
        cwd : Path
            A pasta de trabalho.
        env : Mapping[str, str]
            O ambiente completo.
        log : Path or None, optional
            Arquivo de log, como em ``run``.

        Returns
        -------
        int
            O status do primeiro comando que falhou, ou 0.
        """
        for cmd in cmds:
            status = await self.run(cmd, cwd, env, log)
            if status:
                return status
        return 0

    def stop(self) -> None:
        """Termina os comandos em execução e recusa os novos."""
        self._stopped = True
        for proc in self._procs:
            with contextlib.suppress(ProcessLookupError):
                os.killpg(proc.pid, signal.SIGTERM)


def tail(log: Path, lines: int) -> str:
    """Devolve as últimas linhas de um log.

    Parameters
    ----------
    log : Path
        O arquivo.
    lines : int
        Quantas linhas.

    Returns
    -------
    str
        O fim do arquivo, vazio se ele não existe.
    """
    if not log.exists():
        return ""
    text = log.read_text(encoding="utf-8", errors="replace")
    return "\n".join(text.splitlines()[-lines:])


def failure(log: Path, lines: int, message: str) -> LibsError:
    """Mostra o fim de um log no stderr e devolve o erro do estágio.

    Parameters
    ----------
    log : Path
        O log do comando que falhou.
    lines : int
        Quantas linhas do fim mostrar.
    message : str
        A mensagem do erro.

    Returns
    -------
    LibsError
        O erro, com status 1, para quem chamou levantar.
    """
    print(tail(log, lines), file=sys.stderr)
    return LibsError(message)


def run_guarded(job: Coroutine[Any, Any, None], work: Path) -> int:
    """Roda uma tarefa, mostra a falha e apaga a pasta temporária.

    Parameters
    ----------
    job : Coroutine[Any, Any, None]
        A tarefa assíncrona.
    work : Path
        A pasta temporária, apagada no fim.

    Returns
    -------
    int
        0, ou o status do ``LibsError`` que a tarefa levantou.
    """
    try:
        asyncio.run(job)
    except LibsError as error:
        print(error, file=sys.stderr)
        return error.status
    finally:
        shutil.rmtree(work, ignore_errors=True)
    return 0

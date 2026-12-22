"""O que o modelo de threads posix pede além do build comum."""

import re
from pathlib import Path

from libs_build.context import USAGE_STATUS, LibsError

MODELS = ("single", "posix")
YIELD_MACRO = "_GLIBCXX_USE_SCHED_YIELD"


def define_sched_yield(config: Path) -> None:
    """Define ``_GLIBCXX_USE_SCHED_YIELD`` no ``c++config.h``.

    O ``--enable-libstdcxx-time`` do GCC, no modo auto, não tem caso
    para o alvo elf, e sem a macro o ``std::this_thread::yield()``
    compila para um retorno vazio.

    Parameters
    ----------
    config : Path
        O ``c++config.h`` da variante.

    Raises
    ------
    LibsError
        Se o cabeçalho não tem a linha da macro para definir.
    """
    text = config.read_text(encoding="utf-8")
    pattern = re.compile(rf"^/\* #undef {YIELD_MACRO} \*/$", re.MULTILINE)
    config.write_text(
        pattern.sub(f"#define {YIELD_MACRO} 1", text), encoding="utf-8"
    )
    defined = f"#define {YIELD_MACRO} 1"
    if defined not in config.read_text(encoding="utf-8").splitlines():
        message = f"could not define {YIELD_MACRO} in c++config.h"
        raise LibsError(message)


def check_threads(env: dict[str, str]) -> None:
    """Confere o modelo de threads e o ``pthread.h`` do posix.

    Parameters
    ----------
    env : dict[str, str]
        O ambiente, que recebe os valores definitivos.

    Raises
    ------
    LibsError
        Com status 2, se o modelo é inválido ou falta o ``pthread.h``.
    """
    model = env.setdefault("LIBS_THREADS", "single")
    if model not in MODELS:
        raise LibsError("--threads must be single or posix", USAGE_STATUS)
    if model == "single":
        return
    given = env.get("LIBS_PTHREAD_INCLUDE", "")
    header = Path(given) / "pthread.h"
    if not (given and header.is_file() and header.stat().st_size):
        message = "--threads posix needs LIBS_PTHREAD_INCLUDE with pthread.h"
        raise LibsError(message, USAGE_STATUS)
    env["LIBS_PTHREAD_INCLUDE"] = str(Path(given).resolve())
    # O pthread.h do porte não tem rwlock: o configure não o procura,
    # e o std::shared_mutex usa a implementação da libstdc++.
    env["ac_cv_type_pthread_rwlock_t"] = "no"

"""Grappe PostgreSQL temporaire pour les tests (utilisée si DGP_TEST_DATABASE_URL n'est pas défini).

Lance initdb et pg_ctl depuis /usr/lib/postgresql/<version>/bin. En tant que root, les commandes
s'exécutent sous l'utilisateur système « postgres » (initdb refuse root).
"""
import glob
import os
import shutil
import socket
import subprocess
import tempfile


def _bin(name: str) -> str:
    found = shutil.which(name) or next(iter(sorted(glob.glob(f"/usr/lib/postgresql/*/bin/{name}"), reverse=True)), None)
    if not found:
        raise RuntimeError(f"{name} introuvable : installez PostgreSQL ou définissez DGP_TEST_DATABASE_URL")
    return found


def _free_port() -> int:
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


class TempCluster:
    def __init__(self):
        self.dir = tempfile.mkdtemp(prefix="dgp-pg-")
        self.data = os.path.join(self.dir, "data")
        self.port = _free_port()
        self.as_root = os.geteuid() == 0
        if self.as_root:
            shutil.chown(self.dir, "postgres", "postgres")

    def _run(self, *args: str) -> None:
        cmd = (["runuser", "-u", "postgres", "--"] if self.as_root else []) + list(args)
        subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)

    def start(self) -> str:
        self._run(_bin("initdb"), "-D", self.data, "-U", "postgres", "--auth=trust", "-E", "UTF8", "--locale=C.UTF-8")
        self._run(_bin("pg_ctl"), "-D", self.data, "-w", "-l", os.path.join(self.dir, "log"), "-o",
                  f"-p {self.port} -c listen_addresses=127.0.0.1 -k {self.dir} -c fsync=off", "start")
        self._run(_bin("createdb"), "-h", "127.0.0.1", "-p", str(self.port), "-U", "postgres", "dgp_test")
        return f"postgresql+psycopg://postgres@127.0.0.1:{self.port}/dgp_test"

    def stop(self) -> None:
        try:
            self._run(_bin("pg_ctl"), "-D", self.data, "-m", "immediate", "stop")
        finally:
            shutil.rmtree(self.dir, ignore_errors=True)


if __name__ == "__main__":  # usage manuel : python -m tests.pgtemp
    c = TempCluster()
    print(c.start())
    input("Grappe démarrée. Entrée pour arrêter…")
    c.stop()

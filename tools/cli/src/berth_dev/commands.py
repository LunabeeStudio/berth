import subprocess
from typing import Annotated

import typer
from devkit import output, prompt
from devkit.errors import DevError

from berth_dev import core
from berth_dev.paths import REPO_ROOT

VERSION_HELP = "X.Y.Z. Default: the script's choice."

app = typer.Typer()


@app.command()
def release(
    version: Annotated[str | None, typer.Argument(help=VERSION_HELP)] = None,
    dry_run: Annotated[
        bool, typer.Option("--dry-run", help="Show the plan, change nothing.")
    ] = False,
    yes: Annotated[bool, typer.Option("--yes", "-y", help="Do not ask.")] = False,
) -> None:
    """Ship a release: shows the plan, then asks (scripts/release/release.sh)."""

    def work() -> None:
        if not (yes or dry_run or prompt.interactive()):
            raise DevError("no terminal to confirm the release on: pass --yes or --dry-run")
        command = core.release_command(version, dry_run=dry_run, yes=yes)
        # The script asks by itself, so it gets the terminal.
        if subprocess.run(command, cwd=REPO_ROOT, check=False).returncode != 0:
            raise DevError("the release stopped, see above")

    output.guarded(work)

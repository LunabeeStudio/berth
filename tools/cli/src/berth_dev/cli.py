from devkit.cli import DevCli
from devkit.doctor import system as checks
from devkit.macos.app import AttachedMacApp
from devkit.project import Project, SwiftTests

from berth_dev import commands
from berth_dev.paths import REPO_ROOT

BAR = AttachedMacApp(
    process="berth-bar",
    run_command=("scripts/dev/run-bar.sh",),
    build_command=("swift", "build"),
    run_help="Build berth-bar from this checkout and run it next to the installed one. "
    "BERTH_HOME picks another daemon.",
)

dev = DevCli(
    Project(name="berth", root=REPO_ROOT, tests=SwiftTests()),
    apps=[BAR],
    checks=[checks.uv, checks.swift, checks.xcode],
)
dev.add_commands(commands.app)

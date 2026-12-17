import subprocess

import pytest
from devkit.cli import command_names
from typer.testing import CliRunner

from berth_dev import commands
from berth_dev.cli import dev

runner = CliRunner()


def test_verbs():
    assert command_names(dev.app) == {
        "build",
        "doctor",
        "logs",
        "macos",
        "release",
        "stop",
        "test",
    }


def test_release_leaves_the_version_to_the_script(ran):
    assert runner.invoke(dev.app, ["release", "--dry-run"]).exit_code == 0
    assert ran == [["scripts/release/release.sh", "--dry-run"]]


@pytest.fixture
def ran(monkeypatch):
    calls = []

    def fake(command, **_):
        calls.append(command)
        return subprocess.CompletedProcess(command, 0)

    monkeypatch.setattr(commands.subprocess, "run", fake)
    return calls


def test_release_without_a_terminal_needs_yes(ran):
    result = runner.invoke(dev.app, ["release", "1.2.3"])
    assert result.exit_code == 1 and "--yes" in result.output
    assert ran == []


def test_release_passes_its_options_to_the_script(ran):
    assert runner.invoke(dev.app, ["release", "1.2.3", "--dry-run"]).exit_code == 0
    assert runner.invoke(dev.app, ["release", "1.2.3", "--yes"]).exit_code == 0
    assert ran == [
        ["scripts/release/release.sh", "1.2.3", "--dry-run"],
        ["scripts/release/release.sh", "1.2.3", "--yes"],
    ]

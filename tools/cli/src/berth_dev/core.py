from collections.abc import Sequence


def release_command(version: str | None, *, dry_run: bool, yes: bool) -> Sequence[str]:
    """Without a version, the script picks the lowest open milestone."""
    options = [name for name, on in (("--dry-run", dry_run), ("--yes", yes)) if on]
    return ["scripts/release/release.sh", *([version] if version else []), *options]

"""Check the self-contained launcher with synthetic files and a fake Wine."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def fixture(path, contents, executable=False):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(contents)
    if executable:
        path.chmod(0o755)


def check(program, arguments, status, expected, environment):
    result = subprocess.run(
        program + arguments, capture_output=True, text=True, env=environment, timeout=20
    )
    output = result.stdout + result.stderr
    assert result.returncode == status, (result.returncode, output)
    for message in expected:
        assert message in output, output


source = Path(sys.argv[1]).resolve()
with tempfile.TemporaryDirectory(prefix="halfwave-smoke-") as directory:
    root = Path(directory)
    executable = root / "Sample title" / "sample.exe"
    script = root / "preflight.sh"
    shutil.copy2(source, script)
    runtime = root / "Runtime"
    state = root / "Library/Application Support/Halfwave Launcher"
    wine = state / "Runtime-MacBox/wine"
    env = {"HOME": str(root), "PATH": "/usr/bin:/bin:/usr/sbin:/sbin"}
    command = ["/bin/sh", str(script)]
    title_args = ["--title", str(executable)]
    fake_wine = """#!/bin/sh
case "$2" in
    --version) echo 'macbox-gdk 0.1.0' ;;
    inspect) printf 'kind  %s\n' "$(cat "$HOME/fixture-kind")" ;;
    *) printf 'exe=%s\ngame=%s\nargs=%s|%s\n' "$4" "$MACBOX_GAME_DIR" "$5" "$6" ;;
esac
"""
    check(command, ["--help"], 0, ["Usage:"], env)
    check(command, ["--launch"], 2, ["Usage:"], env)
    check(command, [], 1, ["missing the precompiled runtime"], env)
    fixture(runtime / "wine/bin/wine", fake_wine, executable=True)
    fixture(runtime / "wine/bin/wineserver", fake_wine, executable=True)
    fixture(runtime / "gdk-run.exe", "test fixture")
    fixture(runtime / "metal/x86_64-windows/macbox_metal.dll", "stub")
    fixture(runtime / "metal/x86_64-unix/macbox_metal.so", "stub")
    fixture(runtime / "macbox-defaults.sh", "d MACBOX_DSTORAGE_WORKERS 6\n")

    check(command, [], 1, ["Import the Apple Game Porting Toolkit"], env)
    check(command, ["--import-gptk", str(root / "absent.dmg")], 1, ["Select an Apple Game Porting Toolkit disk image"], env)

    fixture(wine / "lib/external/D3DMetal.framework/Versions/A/D3DMetal", "stub")
    fixture(wine / "lib/external/D3DMetal.framework/Versions/A/Resources/libmetalirconverter.dylib", "stub")
    fixture(wine / "lib/wine/x86_64-windows/d3d12.dll", "stub")
    fixture(wine / "bin/wine", fake_wine, executable=True)
    check(command, [], 0, ["MacBox GDK runs", "No title executable supplied"], env)
    check(command, title_args, 1, ["Select a readable local title executable"], env)

    fixture(executable, "MZ synthetic test header")
    fixture(root / "fixture-kind", "dll")
    check(command, title_args + ["--launch"], 1, ["could not inspect"], env)

    fixture(root / "fixture-kind", "exe")
    wine_dir = "Z:" + str(executable.parent.resolve()).replace("/", "\\")
    check(command, title_args, 0, ["recognizes the selected", "does not establish title compatibility"], env)
    check(command, title_args + ["--launch"], 0, [
        f"exe={wine_dir}\\sample.exe", f"game={wine_dir}", "args=--console|series-s"
    ], env)
print("Precompiled launcher smoke checks passed.")

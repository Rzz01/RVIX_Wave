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
    game = root / "Game fixture"
    script = root / "preflight.sh"
    shutil.copy2(source, script)
    runtime = root / "Runtime"
    state = root / "Library/Application Support/Halfwave Launcher"
    wine = state / "Runtime-0.2.0/wine"
    env = {"HOME": str(root), "PATH": "/usr/bin:/bin:/usr/sbin:/sbin"}
    command = ["/bin/sh", str(script)]
    game_args = ["--game", str(game)]
    expected = "b99f876b74d4a77f03af5f878223b27bd647b5c35a79d5decd9f716504239e93"
    fake_wine = f"""#!/bin/sh
case "$2" in
    --version) echo 'victory 0.1.0' ;;
    inspect) printf 'blake3  %s\\n' "$(cat "$HOME/fixture-hash")" ;;
    *) printf 'exe=%s\\ngame=%s\\nargs=%s|%s\\n' "$4" "$VICTORY_GAME_DIR" "$5" "$6" ;;
esac
"""
    check(command, ["--help"], 0, ["Usage:"], env)
    check(command, ["--launch"], 2, ["Usage:"], env)
    check(command, [], 1, ["missing the precompiled runtime"], env)
    fixture(runtime / "wine/bin/wine", fake_wine, executable=True)
    fixture(runtime / "wine/bin/wineserver", fake_wine, executable=True)
    fixture(runtime / "victory.exe", "test fixture")
    fixture(runtime / "play-main-mac.sh", "#!/bin/sh\nexec \"$HALFWAVE_WINE/bin/wine\" \"$HALFWAVE_ENGINE\" run --execute \"$@\"\n", executable=True)

    check(command, [], 1, ["Import the Apple Game Porting Toolkit"], env)
    check(command, ["--import-gptk", str(root / "absent.dmg")], 1, ["Select an Apple Game Porting Toolkit disk image"], env)

    fixture(wine / "lib/external/D3DMetal.framework/Versions/A/D3DMetal", "stub")
    fixture(wine / "lib/wine/x86_64-windows/d3d12.dll", "stub")
    fixture(wine / "bin/wine", fake_wine, executable=True)
    check(command, [], 0, ["VIctory runs", "No game directory supplied"], env)
    check(command, game_args, 1, ["game directory cannot be opened"], env)
    game.mkdir()
    check(command, game_args + ["--launch"], 1, ["MISSING  Readable game_scarlett_master.exe"], env)

    fixture(game / "game_scarlett_master.exe", "MZ synthetic test header")
    fixture(game / "appdata0.rpf", "incorrect archive")
    fixture(root / "fixture-hash", "wrong")
    (game / "pack").mkdir()
    check(command, game_args, 1, ["could not be verified", "MISSING  Readable RPF9"], env)

    fixture(game / "appdata0.rpf", "9FPR synthetic test header")
    fixture(root / "fixture-hash", expected)
    wine_path = "Z:" + str(game.resolve()).replace("/", "\\")
    check(command, game_args, 0, ["Executable matches", "RPF9 header"], env)
    check(command, game_args + ["--launch"], 0, [
        f"exe={wine_path}\\game_scarlett_master.exe", f"game={wine_path}", "args=--console|series-s"
    ], env)
print("Precompiled launcher smoke checks passed.")

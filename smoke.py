"""Exercise the CLI and the bundled launcher without game files."""
import os
from pathlib import Path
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
    return output


script, app = map(Path, sys.argv[1:])
script = script.resolve()
app = app.resolve()
commands = [[str(script)], [str(app), "--preflight"]]
with tempfile.TemporaryDirectory(prefix="halfwave-smoke-") as directory:
    root = Path(directory)
    repo = root / "Sample checkout"
    tools = root / "tooling"
    game = root / "Game fixture"
    env = dict(os.environ, HOME=str(root), PATH=f"{tools}:/usr/bin:/bin:/usr/sbin:/sbin")
    env.pop("WINE", None)
    fixture(repo / ".victory-root", "")
    fixture(
        repo / "tools/macos/play-main-mac.sh",
        '#!/bin/sh\nprintf "exe=%s\\ngame=%s\\nargs=%s|%s\\n" "$1" "$VICTORY_GAME_DIR" "$2" "$3"\n',
        executable=True,
    )
    fixture(tools / "cargo", "#!/bin/sh\nexit 0\n", executable=True)
    repo_args = ["--repo", str(repo)]
    game_args = repo_args + ["--game", str(game)]
    for program in commands:
        check(program, ["--help"], 0, ["Usage:"], env)
        check(program, ["--repo"], 2, ["Usage:"], env)
        check(program, ["--repo", str(root / "absent")], 1, ["MISSING  Halfwave checkout"], env)
        check(program, repo_args, 1, ["MISSING  Patched Wine runtime"], env)

    fixture(repo / "target/wine-cx/bin/wine", "#!/bin/sh\nexit 0\n", executable=True)
    for program in commands:
        check(program, repo_args, 1, ["MISSING  Apple D3DMetal"], env)
    fixture(repo / "target/wine-cx/lib/external/D3DMetal.framework/Versions/A/D3DMetal", "stub")
    for program in commands:
        check(program, repo_args, 0, ["No game directory supplied"], env)
        check(program, game_args, 1, ["game directory cannot be opened"], env)
    game.mkdir(exist_ok=True)
    for program in commands:
        check(program, game_args + ["--launch"], 1, ["MISSING  Readable game_scarlett_master.exe"], env)

    fixture(game / "game_scarlett_master.exe", "MZ synthetic test header")
    fixture(game / "appdata0.rpf", "incorrect archive")
    (game / "pack").mkdir()
    fixture(tools / "b3sum", "#!/bin/sh\ncat >/dev/null\nprintf 'wrong  -\\n'\n", executable=True)
    for program in commands:
        check(program, game_args, 1, ["does not match", "MISSING  Readable RPF9"], env)

    fixture(game / "appdata0.rpf", "9FPR synthetic test header")
    expected = "b99f876b74d4a77f03af5f878223b27bd647b5c35a79d5decd9f716504239e93"
    fixture(tools / "b3sum", f"#!/bin/sh\ncat >/dev/null\nprintf '{expected}  -\\n'\n", executable=True)
    wine_path = "Z:" + str(game.resolve()).replace("/", "\\")
    for program in commands:
        check(program, game_args, 0, ["Executable matches", "RPF9 header"], env)
        check(program, game_args + ["--launch"], 0, [
            f"exe={wine_path}\\game_scarlett_master.exe", f"game={wine_path}", "args=--console|series-s"
        ], env)
print("Standalone CLI and app bundle: all smoke checks passed.")

"""Breaks the code in one place at a time and runs the tests.

Copy this to a scratch folder and fill in ROOT, COMMANDS and CASES. ROOT is a copy
of the workspace, not the workspace itself, and its unchanged tests pass.
Usage: python3 mutation-check.py <suite> [part of a case name]

Each file is restored after its case, also on Ctrl-C and SIGTERM. SIGKILL skips
the restore, so read the diff of the source files after an interrupted run.
"""

import signal
import subprocess
import sys

ROOT = "/absolute/path/to/copy/of/workspace/"

# Only the tests that should notice. `timeout` ends a mutation that hangs. It includes
# the build, so allow several times the normal length on a busy machine.
COMMANDS = {
    "unit": "timeout 90 pytest -q tests/test_feature.py",
}

# (name, file, exact old text, new text). The old text must occur exactly once.
CASES = {
    "unit": [
        ("no age limit", "src/feature.py", "if age <= MAX_AGE:", "if True:"),
    ],
}

# How a failed test, or a compile error, looks in the output of the runner.
FAILURE_MARKS = ("FAILED", " FAIL ", "error[", "SyntaxError")


def main() -> None:
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
    suite = sys.argv[1]
    wanted = sys.argv[2] if len(sys.argv) > 2 else ""
    for name, file_name, old, new in CASES[suite]:
        if wanted not in name:
            continue
        path = ROOT + file_name
        with open(path) as file:
            original = file.read()
        if original.count(old) != 1:
            print(f"NO MATCH | {name}", flush=True)
            continue
        try:
            with open(path, "w") as file:
                file.write(original.replace(old, new))
            run = subprocess.run(
                ["bash", "-c", COMMANDS[suite]],
                cwd=ROOT,
                capture_output=True,
                text=True,
            )
        finally:
            with open(path, "w") as file:
                file.write(original)
        lines = (run.stdout + run.stderr).splitlines()
        failed = [
            line.strip()[:120]
            for line in lines
            if any(mark in line for mark in FAILURE_MARKS)
        ]
        # "caught" counts only if the list names the test that you expected.
        state = {0: "SURVIVED", 124: "TIMEOUT"}.get(run.returncode, "caught")
        print(f"{state} | {name} | {failed[:3]}", flush=True)


if __name__ == "__main__":
    main()

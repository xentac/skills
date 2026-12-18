#!/usr/bin/env python3
"""Run one Antigravity CLI (`agy`) task in a jail and check that it really answered.

The jail is the privacy boundary. agy's own permission rules are not one: a
`read_file` deny rule still lets its shell `cat` the same file. Inside the jail
agy sees a throwaway clone with the committed files of one revision, the files
given with --file, and system programs. It sees no other part of the home
folder, no git-ignored file, and no credential except its own login. The
network stays open, because agy needs it.

Usage:
  agy_run.py --brief BRIEF.md --repo PATH [--rev REV] [--exclude PATH ...] [--file PATH ...]
  agy_run.py --brief BRIEF.md [--file PATH ...]          # no repo
  agy_run.py --brief FOLLOWUP.md --resume RUN_DIR        # same conversation

Prints the run folder and the report. Exit codes: 0 a finished report, 1 agy
failed or gave no finished report, 2 bad arguments or a missing program.
"""

from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HOME = Path.home()
LOGIN = Path(".gemini/antigravity-cli/antigravity-oauth-token")
END = "END OF REPORT"
# Host paths the jail shows read-only. A missing one is skipped.
SYSTEM = [
    "/nix/store", "/usr", "/bin", "/sbin", "/lib", "/lib64", "/run/current-system",
    "/run/nscd", "/run/systemd/resolve", "/etc/resolv.conf", "/etc/ssl", "/etc/static",
    "/etc/pki", "/etc/passwd", "/etc/group", "/etc/hosts", "/etc/nsswitch.conf",
    "/etc/localtime", "/etc/alternatives", "/etc/ld.so.cache",
]
KEEP_ENV = [
    "NIX_LD", "NIX_LD_LIBRARY_PATH", "SSL_CERT_FILE", "NIX_SSL_CERT_FILE", "LANG", "LOCALE_ARCHIVE",
]
UV_DIRS = [".cache/uv", ".local/share/uv"]


def fail(message: str) -> None:
    print(f"agy_run: {message}", file=sys.stderr)
    sys.exit(2)


def output(*cmd: str) -> str | None:
    r = subprocess.run(cmd, capture_output=True, text=True, stdin=subprocess.DEVNULL)
    return r.stdout.strip() if r.returncode == 0 and r.stdout.strip() else None


def find_bwrap() -> str:
    if found := shutil.which("bwrap"):
        return found
    if shutil.which("nix"):
        built = output("nix", "build", "--no-link", "--print-out-paths", "nixpkgs#bubblewrap")
        if built:
            return f"{built.split()[0]}/bin/bwrap"
    fail("bubblewrap (bwrap) is not installed, and agy must not run without the jail")
    raise AssertionError


def resolve(repo: Path, rev: str) -> str:
    """A git commit id for a git revision or a jj revset."""
    sha = output("git", "-C", str(repo), "rev-parse", "--verify", "--quiet", f"{rev}^{{commit}}")
    if not sha and shutil.which("jj"):
        sha = output("jj", "-R", str(repo), "--ignore-working-copy", "log", "--no-graph",
                     "-r", rev, "-T", 'commit_id ++ "\\n"')
    if not sha or len(sha.split()) != 1:
        fail(f"{rev!r} is not exactly one commit in {repo}")
    return sha


def git(repo: Path, *args: str, stdin: str = "", **env: str) -> str:
    r = subprocess.run(["git", "-C", str(repo), *args], capture_output=True, text=True,
                       input=stdin, env={**os.environ, **env})
    if r.returncode:
        fail(f"git {args[0]}: {r.stderr.strip()}")
    return r.stdout.strip()


def clone(repo: Path, rev: str, dest: Path, exclude: list[str]) -> str:
    """Check out `rev` in `dest`. With excludes, `dest` holds only two commits,
    the parent and `rev`, both rewritten without those paths."""
    sha = resolve(repo, rev)
    if not exclude:
        git(dest, "init", "-q")
        git(dest, "fetch", "-q", str(repo), sha)
        git(dest, "checkout", "-q", "--detach", sha)
        return sha
    full = dest.parent / "full"  # never mounted in the jail
    full.mkdir()
    git(full, "init", "-q")
    git(full, "fetch", "-q", str(repo), sha)
    who = {f"GIT_{role}_{k}": v for role in ("AUTHOR", "COMMITTER")
           for k, v in (("NAME", "agy-run"), ("EMAIL", "agy-run@localhost"))}
    made = ""
    parents = git(full, "rev-list", "--parents", "-n", "1", sha).split()[1:2]
    for commit in [*parents, sha]:
        git(full, "read-tree", commit)
        for path in exclude:
            if commit == sha and not git(full, "ls-files", "--", path):
                shutil.rmtree(full)
                fail(f"--exclude {path} matches no committed file")
            git(full, "rm", "-r", "-q", "--cached", "--ignore-unmatch", "--", path)
        made = git(full, "commit-tree", git(full, "write-tree"), *(["-p", made] if made else []),
                   stdin=git(full, "log", "-1", "--format=%B", commit) or "commit", **who)
    git(dest, "init", "-q")
    git(full, "update-ref", "refs/heads/review", made)
    git(dest, "fetch", "-q", str(full), "refs/heads/review")
    git(dest, "checkout", "-q", "--detach", "FETCH_HEAD")
    shutil.rmtree(full)
    return sha


def jail(run: Path, uv_cache: bool) -> list[str]:
    cmd = [find_bwrap(), "--unshare-all", "--share-net", "--die-with-parent", "--new-session",
           "--clearenv", "--proc", "/proc", "--dev", "/dev", "--tmpfs", "/tmp", "--tmpfs", "/run"]
    for p in SYSTEM:
        cmd += ["--ro-bind-try", p, p]
    cmd += ["--bind", str(run / "home"), "/home/agent", "--bind", str(run / "work"), "/work",
            "--ro-bind", str(run / "context"), "/context", "--chdir", "/work"]
    if uv_cache:
        for d in UV_DIRS:
            if (HOME / d).is_dir():
                cmd += ["--overlay-src", str(HOME / d), "--tmp-overlay", f"/home/agent/{d}"]
    # Only programs the jail can see: tools under the home folder are not there.
    seen = ("/nix/store", "/usr", "/bin", "/run/current-system")
    path = [p for p in os.environ.get("PATH", "").split(":") if p.startswith(seen)]
    env = {"HOME": "/home/agent", "PATH": ":".join(path) or "/usr/bin:/bin", "TERM": "dumb"}
    env |= {k: os.environ[k] for k in KEEP_ENV if k in os.environ}
    for k, v in env.items():
        cmd += ["--setenv", k, v]
    return cmd


def main() -> int:
    ap = argparse.ArgumentParser(description=(__doc__ or "").split("\n")[0])
    ap.add_argument("--brief", required=True, type=Path, help="file with the task for agy")
    ap.add_argument("--repo", type=Path, help="git or colocated jj repo or workspace")
    ap.add_argument("--rev", default="HEAD", help="git revision or jj revset (default HEAD)")
    ap.add_argument("--exclude", action="append", default=[], metavar="PATH",
                    help="committed path to leave out, with its history")
    ap.add_argument("--file", action="append", default=[], type=Path, help="copy into /context")
    ap.add_argument("--resume", type=Path, help="run folder of an earlier run")
    ap.add_argument("--model", default="gemini-4-neon-high", help="slug from `agy models`")
    ap.add_argument("--timeout", type=int, default=20, help="minutes (default 20)")
    ap.add_argument("--uv-cache", action="store_true",
                    help="show the host's uv cache, copy-on-write, for `uv run` tests")
    a = ap.parse_args()

    agy = shutil.which("agy")
    login = HOME / LOGIN
    if not agy:
        fail("agy is not installed")
    if not login.is_file():
        fail(f"no login file at ~/{LOGIN}: the user runs `agy login` first")
    if not a.brief.is_file():
        fail(f"no brief at {a.brief}")

    extra: list[str] = []
    if a.resume:
        if a.repo or a.file or a.exclude:
            fail("--resume keeps the first run's files; start a new run for new ones")
        run = a.resume.resolve()
        try:
            extra = ["--conversation", json.loads((run / "result.json").read_text())["conversation_id"]]
        except (OSError, ValueError, KeyError):
            fail(f"{run} holds no finished run to resume")
    else:
        if a.exclude and not a.repo:
            fail("--exclude needs --repo")
        run = Path(tempfile.mkdtemp(prefix="agy-run."))
        for d in ("home", "work", "context"):
            (run / d).mkdir()
        for f in a.file:
            if not f.is_file():
                fail(f"no file at {f}")
            if (run / "context" / f.name).exists():
                fail(f"two --file arguments are named {f.name}")
            shutil.copy(f, run / "context")
        if a.repo:
            print(f"commit: {clone(a.repo.resolve(), a.rev, run / 'work', a.exclude)}")
    print(f"run: {run}", flush=True)

    prompt = (
        f"{a.brief.read_text()}\n\n---\nYou run unattended: nobody can answer a question. "
        "The current folder /work is a throwaway copy, so you may run tests and make scratch "
        "edits there; they are discarded. Extra files, if any, are in /context. Your final "
        f"message is the whole report. End it with a line that says exactly: {END}\n"
    )
    token = run / "home" / LOGIN
    token.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy(login, token)
    # The jail replaces agy's prompts and its own sandbox, so agy skips both.
    cmd = [*jail(run, a.uv_cache), "--", agy, "-p", prompt, "--model", a.model,
           "--output-format", "json", "--dangerously-skip-permissions",
           "--print-timeout", f"{a.timeout}m", *extra]
    try:
        r = subprocess.run(cmd, stdin=subprocess.DEVNULL, capture_output=True, text=True,
                           timeout=a.timeout * 60 + 60)
        out, err = r.stdout, r.stderr
    except subprocess.TimeoutExpired:
        out, err = "", f"killed after {a.timeout + 1} minutes"
    finally:
        token.unlink(missing_ok=True)

    try:
        result = json.loads(out)
    except ValueError:
        result = {}
    report = (result.get("response") or "").strip()
    problems = []
    if result.get("status") != "SUCCESS":
        problems.append(f"status {result.get('status')}: {result.get('error') or err.strip()[-500:]}")
    if result.get("denied_actions"):
        problems.append(f"denied actions: {result['denied_actions']}")
    if END not in report[-200:]:
        problems.append("the report has no end line, so agy stopped early")
    if result:
        (run / "result.json").write_text(json.dumps(result, indent=2))
    (run / "report.md").write_text(report + "\n")
    print(f"model: {a.model}  seconds: {result.get('duration_seconds', 0):.0f}")
    print(f"\n{report}")
    for p in problems:
        print(f"agy_run: NOT A FINISHED REPORT: {p}", file=sys.stderr)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())

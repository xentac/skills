#!/usr/bin/env python3
"""Gather what's in flight and what could be next, for one or more GitHub repos.

Reads GitHub issues (sub-issues and native blocked-by edges), the local jj or
git state of the repo in the current directory, and recent Hermes chats.
Writes a JSON dump and a self-contained HTML map, and prints a compact text
summary for the agent to read.

Read-only: never writes to GitHub, the repo or any state.db.

Usage:
  next.py [--repo OWNER/NAME ...] [--all] [--markdown PATH] [--html PATH]
          [--json PATH]
          [--days N]
"""

from __future__ import annotations

import argparse
import datetime as dt
import glob
import html
import json
import os
import re
import sqlite3
import subprocess
import sys
from pathlib import Path

ISSUE_FIELDS = """
  number title url state createdAt updatedAt closedAt
  bodyText
  labels(first: 20) { nodes { name } }
  assignees(first: 5) { nodes { login } }
  parent { number }
  subIssuesSummary { total completed }
  subIssues(first: 50) { nodes { number state } }
  blockedBy(first: 20) { nodes { number state repository { nameWithOwner } } }
  comments { totalCount }
"""

OPEN_QUERY = """
query($owner: String!, $name: String!, $after: String) {
  repository(owner: $owner, name: $name) {
    issues(first: 50, states: OPEN, after: $after,
           orderBy: {field: CREATED_AT, direction: ASC}) {
      pageInfo { hasNextPage endCursor }
      nodes { %s }
    }
  }
}
""" % ISSUE_FIELDS

ISSUE_REF = re.compile(r"(?:#|\b(?:wip|issue|spec|attic)[/-]|^)(\d{1,6})\b")


def run(cmd: list[str], cwd: str | None = None) -> str | None:
    try:
        out = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True,
                             timeout=60)
    except (OSError, subprocess.TimeoutExpired):
        return None
    return out.stdout if out.returncode == 0 else None


def gh_graphql(query: str, **variables: str | None) -> dict:
    cmd = ["gh", "api", "graphql", "-f", f"query={query}"]
    for key, value in variables.items():
        if value is not None:
            cmd += ["-F", f"{key}={value}"]
    out = run(cmd)
    if out is None:
        raise RuntimeError(f"gh api graphql failed for {variables}")
    return json.loads(out)


def repo_from_cwd() -> str | None:
    out = run(["gh", "repo", "view", "--json", "nameWithOwner",
               "-q", ".nameWithOwner"])
    return out.strip() if out else None


def repos_with_recent_activity(days: int) -> list[str]:
    since = (dt.date.today() - dt.timedelta(days=days)).isoformat()
    out = run(["gh", "search", "issues", "--owner", "@me", "--state", "open",
               f"--updated=>={since}", "--limit", "200",
               "--json", "repository", "-q", ".[].repository.nameWithOwner"])
    if not out:
        # `--owner @me` isn't accepted everywhere; fall back to the login.
        login = (run(["gh", "api", "user", "-q", ".login"]) or "").strip()
        out = run(["gh", "search", "issues", "--owner", login, "--state",
                   "open", f"--updated=>={since}", "--limit", "200",
                   "--json", "repository", "-q",
                   ".[].repository.nameWithOwner"]) or ""
    return sorted({line for line in out.splitlines() if line})


def fetch_open(repo: str) -> list[dict]:
    owner, name = repo.split("/", 1)
    issues, after = [], None
    while True:
        data = gh_graphql(OPEN_QUERY, owner=owner, name=name, after=after)
        page = data["data"]["repository"]["issues"]
        issues += page["nodes"]
        if not page["pageInfo"]["hasNextPage"]:
            return issues
        after = page["pageInfo"]["endCursor"]


def fetch_recently_closed(repo: str, days: int) -> list[dict]:
    since = (dt.date.today() - dt.timedelta(days=days)).isoformat()
    out = run(["gh", "issue", "list", "-R", repo, "--state", "closed",
               "--search", f"closed:>={since}", "--limit", "50",
               "--json", "number,title,closedAt,url"])
    return json.loads(out) if out else []


def size_of(issue: dict) -> str:
    """A rough size: sub-issue count for parents, body length for leaves."""
    total = (issue.get("subIssuesSummary") or {}).get("total") or 0
    if total:
        return f"{total} sub"
    words = len((issue.get("bodyText") or "").split())
    return "S" if words < 150 else "M" if words < 500 else "L"


def classify(issue: dict, open_numbers: set[int], in_flight: set[int]) -> str:
    labels = {l["name"] for l in issue["labels"]["nodes"]}
    blockers = [b for b in issue["blockedBy"]["nodes"] if b["state"] == "OPEN"]
    if (issue.get("subIssuesSummary") or {}).get("total"):
        return "parent"  # epics and maps get their own section, with a bar
    if issue["number"] in in_flight or issue["assignees"]["nodes"]:
        return "in-flight"
    if blockers:
        return "blocked"
    if "ready-for-human" in labels:
        return "you"
    if "ready-for-agent" in labels:
        return "agent"
    if "needs-triage" in labels or "needs-info" in labels:
        return "triage"
    return "unlabelled"


def local_vcs(path: str) -> dict:
    """Unmerged local work, each item with the issue numbers it mentions."""
    items: list[dict] = []
    if Path(path, ".jj").exists() or run(["jj", "root"], cwd=path):
        tmpl = ('change_id.shortest(8) ++ "\\t" ++ bookmarks.join(",") ++ '
                '"\\t" ++ working_copies ++ "\\t" ++ '
                'description.first_line() ++ "\\n"')
        out = run(["jj", "log", "--no-graph", "--ignore-working-copy",
                   "-r", "mutable() ~ empty()", "-T", tmpl], cwd=path) or ""
        for line in out.splitlines():
            change, bookmarks, wcs, desc = (line.split("\t") + [""] * 4)[:4]
            text = f"{bookmarks} {desc}"
            items.append({
                "kind": "jj", "id": change, "bookmarks": bookmarks,
                "workspaces": wcs.strip(), "desc": desc,
                "issues": sorted({int(n) for n in ISSUE_REF.findall(text)}),
            })
        ws = run(["jj", "workspace", "list", "--ignore-working-copy"],
                 cwd=path) or ""
        workspaces = [l.split(":")[0] for l in ws.splitlines() if l]
        return {"vcs": "jj", "items": items, "workspaces": workspaces}
    if run(["git", "rev-parse", "--git-dir"], cwd=path):
        base = "main" if run(["git", "rev-parse", "--verify", "main"],
                             cwd=path) else "master"
        out = run(["git", "for-each-ref", "refs/heads", "--no-merged", base,
                   "--format=%(refname:short)\t%(contents:subject)"],
                  cwd=path) or ""
        for line in out.splitlines():
            branch, desc = (line.split("\t") + [""])[:2]
            items.append({
                "kind": "git", "id": branch, "bookmarks": branch,
                "workspaces": "", "desc": desc,
                "issues": sorted({int(n) for n in
                                  ISSUE_REF.findall(f"{branch} {desc}")}),
            })
        dirty = bool((run(["git", "status", "--short"], cwd=path) or "").strip())
        return {"vcs": "git", "items": items, "workspaces": [],
                "dirty": dirty}
    return {"vcs": None, "items": [], "workspaces": []}


def hermes_root() -> Path:
    home = Path(os.environ.get("HERMES_HOME", Path.home() / ".hermes"))
    return home.parent.parent if home.parent.name == "profiles" else home


def recent_chats(repo_paths: list[str], days: int) -> list[dict]:
    """Unarchived top-level chats active recently, from every profile."""
    root = hermes_root()
    dbs = {"default": root / "state.db"}
    for db in glob.glob(str(root / "profiles" / "*" / "state.db")):
        dbs[Path(db).parent.name] = Path(db)
    cutoff = dt.datetime.now().timestamp() - days * 86400
    chats = []
    for profile, db in dbs.items():
        if not db.exists():
            continue
        try:
            con = sqlite3.connect(f"file:{db}?mode=ro", uri=True, timeout=2)
            rows = con.execute(
                "select id, title, cwd, last_activity_at, message_count "
                "from sessions where parent_session_id is null "
                "and archived = 0 and hidden = 0 and message_count > 0 "
                "and coalesce(last_activity_at, started_at) > ?",
                (cutoff,)).fetchall()
            con.close()
        except sqlite3.Error:
            continue
        for sid, title, cwd, last, count in rows:
            in_repo = any(cwd and (cwd == p or cwd.startswith(p + "/"))
                          for p in repo_paths)
            numbers = sorted({int(n) for n in
                              re.findall(r"#(\d{1,6})", title or "")})
            if in_repo or numbers:
                chats.append({
                    "profile": profile, "id": sid, "title": title or "",
                    "cwd": cwd, "last": last, "messages": count,
                    "issues": numbers, "in_repo": in_repo,
                })
    return sorted(chats, key=lambda c: c["last"] or 0, reverse=True)


def gather(repos: list[str], days: int) -> dict:
    cwd = os.getcwd()
    here = repo_from_cwd()
    local = local_vcs(cwd) if here else {"vcs": None, "items": []}
    chats = recent_chats([cwd] if here else [], days)
    result = {"generated": dt.datetime.now().isoformat(timespec="minutes"),
              "repos": []}
    for repo in repos:
        issues = fetch_open(repo)
        open_numbers = {i["number"] for i in issues}
        mine_local = local["items"] if repo == here else []
        mine_chats = [c for c in chats if repo == here and c["in_repo"]]
        in_flight = {n for item in mine_local for n in item["issues"]}
        in_flight |= {n for c in mine_chats for n in c["issues"]}
        in_flight &= open_numbers
        for issue in issues:
            issue["size"] = size_of(issue)
            issue["status"] = classify(issue, open_numbers, in_flight)
            issue["labels"] = [l["name"] for l in issue["labels"]["nodes"]]
            issue["assignees"] = [a["login"] for a in issue["assignees"]["nodes"]]
            issue["blockers"] = [b["number"] for b in issue["blockedBy"]["nodes"]
                                 if b["state"] == "OPEN"]
            issue["children"] = [s["number"] for s in issue["subIssues"]["nodes"]]
            issue["parent"] = (issue.get("parent") or {}).get("number")
            issue["chats"] = [c["title"] for c in mine_chats
                              if issue["number"] in c["issues"]]
            issue["local"] = [i["bookmarks"] or i["id"] for i in mine_local
                              if issue["number"] in i["issues"]]
            for key in ("bodyText", "blockedBy", "subIssues"):
                issue.pop(key, None)
        result["repos"].append({
            "repo": repo, "issues": issues,
            "closed": fetch_recently_closed(repo, days),
            "local": local if repo == here else None,
            "chats": mine_chats,
        })
    return result


STATUS_LABEL = {
    "in-flight": "In flight", "you": "Waiting on you",
    "agent": "Ready for an agent", "triage": "Needs triage",
    "blocked": "Blocked", "unlabelled": "Unlabelled", "parent": "Epic / map",
}


def text_summary(data: dict) -> str:
    lines = [f"generated {data['generated']}"]
    for r in data["repos"]:
        issues = {i["number"]: i for i in r["issues"]}
        lines.append(f"\n## {r['repo']}  ({len(issues)} open, "
                     f"{len(r['closed'])} closed recently)")
        for status in ("in-flight", "you", "agent", "triage", "blocked",
                       "unlabelled"):
            group = [i for i in issues.values() if i["status"] == status]
            if not group:
                continue
            lines.append(f"{STATUS_LABEL[status]}:")
            for i in group:
                extra = []
                if i["parent"]:
                    extra.append(f"in #{i['parent']}")
                if i["blockers"]:
                    extra.append("blocked by " + ", ".join(
                        f"#{n}" for n in i["blockers"]))
                if i["local"]:
                    extra.append("local: " + ", ".join(i["local"]))
                if i["chats"]:
                    extra.append("chat: " + "; ".join(i["chats"][:2]))
                lines.append(f"  #{i['number']} [{i['size']}] {i['title']}"
                             + (f"  ({'; '.join(extra)})" if extra else ""))
        parents = [i for i in issues.values() if i["status"] == "parent"]
        if parents:
            lines.append("Epics / maps:")
            for p in parents:
                s = p.get("subIssuesSummary") or {}
                flags = []
                if p["assignees"]:
                    flags.append("assigned " + ",".join(p["assignees"]))
                if p["blockers"]:
                    flags.append("blocked by " + ", ".join(
                        f"#{n}" for n in p["blockers"]))
                if s.get("total") and s.get("completed") == s.get("total"):
                    flags.append("ALL CHILDREN CLOSED")
                lines.append(f"  #{p['number']} {p['title']}: "
                             f"{s.get('completed', 0)}/{s.get('total', 0)} done"
                             + (f"  ({'; '.join(flags)})" if flags else ""))
        local = r.get("local")
        if local and local["items"]:
            orphans = [i for i in local["items"] if not i["issues"]]
            lines.append(f"Local {local['vcs']}: {len(local['items'])} unmerged "
                         f"changes, {len(orphans)} with no issue number; "
                         f"workspaces: {', '.join(local['workspaces']) or '-'}")
            for i in orphans:
                lines.append(f"  {i['id']} [{i['bookmarks'] or 'no bookmark'}] "
                             f"{i['desc'] or '(no description)'}")
        if r["closed"]:
            lines.append("Closed recently: " + ", ".join(
                f"#{c['number']}" for c in r["closed"][:15]))
    return "\n".join(lines)


MD_MARK = {
    "in-flight": "🔵", "you": "🟠", "agent": "🟢", "blocked": "⛔",
    "triage": "⚪", "unlabelled": "⚪", "parent": "📁",
}


def render_markdown(data: dict) -> str:
    """The map for the chat: every issue reference a GitHub link.

    Epics first (bar, done/total, open children with status and blockers),
    then the open issues outside any epic, one line per status.
    """
    out = ["Key: " + ", ".join(f"{MD_MARK[k]} {STATUS_LABEL[k].lower()}"
                               for k in ("in-flight", "you", "agent",
                                         "blocked", "triage"))]
    for r in data["repos"]:
        issues = {i["number"]: i for i in r["issues"]}
        base = f"https://github.com/{r['repo']}/issues/"

        def ref(n: int) -> str:
            return f"[#{n}]({base}{n})"

        if len(data["repos"]) > 1:
            out.append(f"\n### {r['repo']}")
        parents = sorted(
            (i for i in issues.values() if i["status"] == "parent"),
            key=lambda i: i["number"])
        in_epic: set[int] = set()
        for p in parents:
            s = p.get("subIssuesSummary") or {}
            done, total = s.get("completed", 0), s.get("total", 0)
            filled = round(8 * done / total) if total else 0
            bar = "▰" * filled + "▱" * (8 - filled)
            note = " — all children closed: close it?" if total and done == total else ""
            out.append(f"\n**{ref(p['number'])} {p['title']}** `{bar}` "
                       f"{done}/{total}{note}")
            for n in p["children"]:
                if n not in issues:
                    continue
                in_epic.add(n)
                c = issues[n]
                blk = "".join(f" ⛔ {ref(b)}" for b in c["blockers"])
                out.append(f"- {MD_MARK[c['status']]} {ref(n)} {c['title']} "
                           f"({c['size']}){blk}")
        loose = [i for i in issues.values()
                 if i["number"] not in in_epic and i["status"] != "parent"]
        if loose:
            out.append("\n**Outside any epic**")
            for status in ("in-flight", "you", "agent", "blocked", "triage",
                           "unlabelled"):
                group = [i for i in loose if i["status"] == status]
                if group:
                    out.append(f"- {MD_MARK[status]} {STATUS_LABEL[status]}: "
                               + ", ".join(ref(i["number"]) for i in group))
    return "\n".join(out) + "\n"


CSS = """
:root { --fg: var(--foreground, #1d1d1f); --mu: var(--muted-foreground, #6b6b70);
  --bd: var(--border, #d9d9de); --cd: var(--card, transparent); --ac: var(--accent, #3b6fd8); }
body { margin: 0; color: var(--fg); font: 14px/1.4 var(--font, system-ui, sans-serif); }
h2 { font-size: 16px; margin: 18px 0 8px; } h3 { font-size: 13px; margin: 14px 0 6px;
  color: var(--mu); text-transform: uppercase; letter-spacing: .04em; }
.meta { color: var(--mu); font-size: 12px; }
.lanes { display: grid; gap: 10px; grid-template-columns: repeat(auto-fill, minmax(260px, 1fr)); }
.lane { border: 1px solid var(--bd); border-radius: 8px; padding: 8px 10px; background: var(--cd); }
.lane h3 { margin-top: 2px; }
.card { padding: 4px 0; border-top: 1px dashed var(--bd); } .card:first-of-type { border-top: 0; }
a { color: var(--ac); text-decoration: underline; text-underline-offset: 2px;
  text-decoration-color: color-mix(in srgb, var(--ac) 40%, transparent); }
a:hover { text-decoration-color: var(--ac); }
.num { color: var(--mu); font-variant-numeric: tabular-nums; }
.tag { display: inline-block; font-size: 11px; padding: 0 5px; border-radius: 4px;
  border: 1px solid var(--bd); color: var(--mu); margin-left: 4px; }
.sz-S { } .sz-M { font-weight: 600; } .sz-L { font-weight: 700; }
.epic { border: 1px solid var(--bd); border-radius: 8px; padding: 8px 10px; margin: 8px 0; }
.bar { display: flex; height: 10px; border-radius: 5px; overflow: hidden; margin: 6px 0;
  background: color-mix(in srgb, var(--bd) 50%, transparent); }
.bar span { display: block; height: 100%; }
.s-done { background: #3a9b5c; } .s-in-flight { background: var(--ac); }
.s-agent { background: #8a6cd6; } .s-you { background: #e0912f; }
.s-blocked { background: #c94c4c; } .s-triage, .s-unlabelled, .s-parent { background: #9a9aa2; }
.kids { margin: 4px 0 0 0; padding: 0; list-style: none; }
.kids li { padding: 2px 0; } .dot { display: inline-block; width: 8px; height: 8px;
  border-radius: 4px; margin-right: 6px; }
.legend span { margin-right: 10px; font-size: 12px; color: var(--mu); }
code { font-size: 12px; }
"""


def render_html(data: dict) -> str:
    out = [f"<!doctype html><meta charset=utf-8><meta name=viewport "
           f"content='width=device-width,initial-scale=1'><title>next</title>"
           f"<style>{CSS}</style><div class=meta>generated "
           f"{html.escape(data['generated'])}</div>"]
    legend = "".join(f"<span><i class='dot s-{k}'></i>{v}</span>" for k, v in [
        ("done", "done"), ("in-flight", "in flight"), ("you", "you"),
        ("agent", "agent"), ("blocked", "blocked"), ("triage", "other")])
    for r in data["repos"]:
        issues = {i["number"]: i for i in r["issues"]}
        closed = {c["number"] for c in r["closed"]}
        esc = html.escape
        base = f"https://github.com/{r['repo']}/issues/"

        def ref(n: int, text: str = "") -> str:
            return (f"<a href='{esc(base)}{n}' target=_blank>"
                    f"{esc(text or f'#{n}')}</a>")

        def card(i: dict) -> str:
            tags = "".join(f"<span class=tag>{t}</span>" for t in
                           ([f"in {ref(i['parent'])}"] if i["parent"] else []) +
                           [f"⛔ {ref(n)}" for n in i["blockers"]] +
                           [f"⎇ {esc(b)}" for b in i["local"]] +
                           [f"💬 {esc(c[:30])}" for c in i["chats"][:1]])
            return (f"<div class=card><span class=num>{ref(i['number'])}</span> "
                    f"<a class='sz-{i['size'] if i['size'] in 'SML' else 'L'}' "
                    f"href='{esc(i['url'])}' target=_blank>{esc(i['title'])}</a>"
                    f"<span class=tag>{esc(i['size'])}</span>{tags}</div>")

        out.append(f"<h2>{esc(r['repo'])}</h2><div class=legend>{legend}</div>"
                   "<div class=lanes>")
        for status in ("in-flight", "you", "agent", "blocked", "triage",
                       "unlabelled"):
            group = [i for i in issues.values() if i["status"] == status]
            if group:
                out.append(f"<div class=lane><h3>{STATUS_LABEL[status]} "
                           f"({len(group)})</h3>"
                           + "".join(card(i) for i in group) + "</div>")
        out.append("</div>")

        parents = sorted(
            (i for i in issues.values() if i["status"] == "parent"),
            key=lambda i: (i.get("subIssuesSummary") or {}).get("completed", 0)
            / max((i.get("subIssuesSummary") or {}).get("total", 1), 1))
        if parents:
            out.append("<h3>Epics and maps (bar = sub-issues by state)</h3>")
        for p in parents:
            kids = p["children"]
            states = []
            for n in kids:
                if n in issues:
                    states.append(issues[n]["status"])
                else:
                    states.append("done")
            total = max(len(states), 1)
            order = ["done", "in-flight", "you", "agent", "blocked", "triage",
                     "unlabelled", "parent"]
            bar = "".join(
                f"<span class=s-{s} style='width:{100 * states.count(s) / total:.1f}%' "
                f"title='{s}: {states.count(s)}'></span>"
                for s in order if states.count(s))
            done = sum(1 for s in states if s == "done")
            items = "".join(
                f"<li><i class='dot s-{issues[n]['status']}'></i>"
                f"<span class=num>{ref(n)}</span> {ref(n, issues[n]['title'])}"
                + "".join(f"<span class=tag>⛔ {ref(b)}</span>"
                          for b in issues[n]["blockers"])
                + "</li>" for n in kids if n in issues)
            if done:
                items += (f"<li class=meta><i class='dot s-done'></i>"
                          f"{done} closed</li>")
            note = (" <span class=tag>all children closed: close it?</span>"
                    if kids and done == len(kids) else "")
            out.append(f"<div class=epic><span class=num>{ref(p['number'])}</span> "
                       f"<a href='{esc(p['url'])}' target=_blank>{esc(p['title'])}"
                       f"</a> <span class=meta>{done}/{len(kids)} done</span>{note}"
                       f"<div class=bar>{bar}</div><ul class=kids>{items}</ul></div>")

        local = r.get("local")
        if local and local["items"]:
            rows = "".join(
                f"<div class=card><code>{esc(i['id'])}</code> "
                f"<span class=tag>{esc(i['bookmarks'] or 'no bookmark')}</span>"
                + (f"<span class=tag>ws {esc(i['workspaces'])}</span>"
                   if i["workspaces"] else "")
                + f" {esc(i['desc'] or '(no description)')}"
                + ("" if i["issues"] else " <span class=tag>⚠ no issue</span>")
                + "</div>" for i in local["items"])
            out.append(f"<h3>Local {esc(local['vcs'])}: unmerged work</h3>"
                       f"<div class=lane>{rows}</div>")
        if r["closed"]:
            out.append("<h3>Closed recently</h3><div class=meta>" + ", ".join(
                f"<a href='{esc(c['url'])}' target=_blank>#{c['number']}</a> "
                f"{esc(c['title'][:50])}" for c in r["closed"][:20]) + "</div>")
    return "".join(out)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--repo", action="append", default=[])
    ap.add_argument("--all", action="store_true",
                    help="every repo of yours with open issues updated in --days")
    ap.add_argument("--days", type=int, default=7)
    ap.add_argument("--html")
    ap.add_argument("--markdown",
                    help="write the map as linked Markdown for the chat")
    ap.add_argument("--json")
    args = ap.parse_args()

    repos = list(args.repo)
    if args.all:
        repos += repos_with_recent_activity(max(args.days, 30))
    if not repos:
        here = repo_from_cwd()
        if not here:
            print("not in a GitHub repo; pass --repo OWNER/NAME or --all",
                  file=sys.stderr)
            return 2
        repos = [here]
    repos = list(dict.fromkeys(repos))

    data = gather(repos, args.days)
    if args.json:
        Path(args.json).write_text(json.dumps(data, indent=1))
    if args.html:
        Path(args.html).write_text(render_html(data))
    if args.markdown:
        Path(args.markdown).write_text(render_markdown(data))
    print(text_summary(data))
    return 0


if __name__ == "__main__":
    sys.exit(main())

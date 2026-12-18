---
name: goal-contract
description: >-
  Draft a Hermes /goal completion contract with quality gates for an issue,
  for medium-sized work that should run unattended. Use on /goal-contract
  #N, or when right-size calls a task Medium, or before the user leaves an
  agent working overnight.
argument-hint: "#N | <objective>"
---

# Goal contract

`/goal` keeps a Hermes chat working until a judge model sees the goal met,
and **gates** are shell commands that must pass before it can be judged
done. A contract with gates lets an agent run unattended without stopping
early or calling half-done work finished. Only the user can set a goal (it's a
slash command), so this skill drafts it and the user pastes it.

## Gather

1. The issue: `gh issue view N --json title,body,labels,comments`. Its
   acceptance criteria become the outcome and verification.
2. The repo's gates, in this order:
   - a `## Gates` section in `AGENTS.md`, if there is one;
   - otherwise the task runner (`just --summary`, `Makefile`,
     `package.json` scripts): lint, format check, type check, tests, and
     any compare/acceptance check;
   - otherwise ask the user what proves the work.

   Prefer the fast test target for iterating, and the full suite as the gate.
3. Hard rules from `AGENTS.md` (things never to run or touch): these become
   constraints.
4. Where the work lands: a `<N>-<slug>` bookmark if it will outlive the
   chat, trunk if it lands in one sitting (see `right-size` section 6).

## Draft

Give the user one block to paste, then the gate commands:

```text
/goal <outcome in one line> (#N)
verify: <gate commands, joined with &&> pass; <issue's acceptance check>
constraints: AGENTS.md hard rules; <issue-specific: no API calls, ...>
boundaries: <bookmark or files in scope>; commit messages end in (#N)
stop when: a choice touches privacy, data sharing, a metric definition
or anything irreversible; or one gate fails three times for one reason
```

```text
/goal gate add <lint and type check>
/goal gate add --freeze <test dir> <full test command>
```

`--freeze` stops the agent from passing a gate by editing what it checks.
Freeze the existing tests, not new ones the task must add.

Also tell the agent that will run the goal (put it in the outcome line or a
first message):

- decide-and-log per `right-size` section 3, and finish with the **Assumed**
  list and an independent review subagent's findings fixed or listed;
- comment on the issue at the end (what's done, verified, left).

## Check before handing over

- Every `verify` command exists and runs in this repo (run `--help` or a
  dry run if unsure).
- Nothing in `verify` needs a key, network access or a step only the user
  may run. If one does, move it to `stop when`.
- The outcome is one end state, not a list of steps.

Hermes can also draft a contract itself with `/goal draft <objective>`;
this skill adds the repo's gates and hard rules, which the drafter doesn't
know.

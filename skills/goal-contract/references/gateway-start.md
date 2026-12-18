# Starting a goal chat over the gateway

`hermes-chats goal` and `hermes-chats goals` do all of this. Read on when
they aren't installed, when you change them, or to repair a goal.

How to create a chat, set its goal and gates, and start the first turn with
nothing for the user to paste. Also: reading goal state, repairing a running
goal, and testing changes to this flow safely.

## Why the first message can't be `/goal`

`prompt.submit` with `/goal ...` runs the command, but a local chat's first
turn (the kickoff) then goes into a queue nothing reads. The goal shows
`active` with 0 turns until someone sends a plain message. `slash.exec`
hands the kickoff back to the client instead, and the client submits it.

## Sequence

Use one WebSocket connection to the profile's gateway. `hermes -p <profile>
gateway attach --json` prints the URL and a single-use ticket (30 s); pass
the subprotocols `hermes-gateway-v1` and `hermes-gateway-ticket.<ticket>`,
and never print the ticket. Requests are JSON-RPC; skip frames whose `id`
isn't yours, since events arrive in between.

1. `session.create` with `request_id`, `source: "gui"`, `cwd`,
   `cwd_explicit: true`, and `project_id` when known. Leave out `title`:
   with a title another chat holds, this returns that chat. Rename the new
   chat with `session.mutate` instead; a taken title fails there with a
   bare "internal error" (code -32603).
2. `slash.exec` with `command: "/goal -- <headline and contract lines>"`.
   The `--` keeps a goal that starts with a control word ("resume",
   "pause") from running as that command. The reply has `type: "send"`
   and the kickoff text in `message`.
3. `slash.exec` with `command: "/goal gate add <command>"`, once per gate.
4. `session.control.read`: compare the status, contract and gate list in
   `control.goal` with what you sent. Stop here if they differ; no
   turn has run yet.
5. `prompt.submit` with a `submission_id`. `message` holds only the
   headline, so append the `verify`, `constraints`, `boundaries` and `stop
   when` lines: the agent otherwise doesn't see them in its first turn.
6. Poll `prompt.receipt` with the returned `admission_id` until the status
   leaves `queued`. `started` proves the turn runs. `terminal` alone does
   not: a message Hermes answers itself also ends `completed`, so look for
   a model event (`agent.step`, `tool.*`, `*.delta`) too.

Keep the `request_id` and `submission_id` for retries: repeating a call with
the same id returns the same chat or the same turn, never a second one.

## Reading goal state

A chat can look alive while its goal is paused. `session.control.read`
returns the goal for a chat you are attached to. For every chat in a
profile, read its `state.db` read-only (`file:<path>?mode=ro`): the
`state_meta` rows keyed `goal:<session id>` hold JSON with `status`,
`turns_used`, `paused_reason`, `last_verdict`, `last_reason` and `gates`.

| State | Means | Next step |
| --- | --- | --- |
| `active`, 0 turns, no messages | the kickoff was lost | send the start message |
| `paused`, "Interrupted by user" | text sent mid-turn paused it | `/goal resume` once the turn ends |
| `paused`, "quality gate exhausted" | a gate failed past its retries | fix or remove the gate, then resume |
| `paused`, "waiting on you" | the judge saw a question for the user | answer it in the chat |

## Repairing a goal that is already running

- First check whether the work is already finished (issue closed, closing
  comment posted). A paused goal over finished work needs `/goal clear`,
  not a repaired gate and a resume.
- `/goal gate add` and `/goal status` are safe during a turn.
- A new `/goal <text>` replaces the goal, drops every gate, and mid-turn its
  kickoff counts as the user interrupting, which pauses the new goal. Add
  what's missing instead of setting the goal again.
- Send `/goal resume` after the current turn ends: it also produces a
  message, which mid-turn can pause the goal again.

## Testing changes to this flow

Test against a throwaway gateway, never the user's. One gateway serves the
whole host, so a separate `HERMES_HOME` alone still attaches to the real
one. Start it with `env -i` and its own `HOME`, `HERMES_HOME` and
`XDG_RUNTIME_DIR` in a scratch folder, with a config that points at a local
stub of an OpenAI-compatible model. Before any call, assert that
`endpoint.profile_id` in the `gateway attach` output is the scratch home;
the port is not a reliable check. The stub's request log is the proof that
a turn ran. Bundled skills are copied in read-only: `chmod -R u+w` the
scratch folder before deleting it.

Run the same Hermes binary as the user's gateway service, so the result
carries over. Try new client code there before writing a fake gateway for
unit tests: a fake repeats your guesses about reply shapes and error codes.
Cover a repeated start, a start that failed half way, a taken title, a gate
that never passes and a slow first turn.

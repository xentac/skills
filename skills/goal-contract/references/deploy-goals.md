# Goals that deploy a service or edit host config

Read this when the goal changes a host-config repo (NixOS, Ansible), an
access policy repo, or anything whose last step is a deploy. The run
prepares the change. The user normally holds the secrets, the merge and the
deploy, so the end state is "ready to deploy, with the exact commands",
never "deployed".

## While gathering

1. **Read the config repo's own `AGENTS.md` and runbook.** They say which
   commands are the user's (deploy, refresh, promote), where agent
   workspaces go, and how a feature reaches a host. Use their verbs in the
   user's steps: a step that puts a feature in flight and a step that lands
   it on trunk are often different commands, and the deploy may need only
   the first.
2. **Fetch the current remote before judging a policy or config file.** The
   local clone may sit on an old merged branch. Branch from the remote
   trunk.
3. **Probe how the host config gets the service.** For a flake input, run
   `nix flake metadata <url>`. A private GitHub repo answers 404 to a
   `github:` URL without a token; `git+ssh://git@github.com/OWNER/REPO?ref=<trunk>`
   uses the SSH key of the person who builds. Check that CI, which has no
   such key, only evaluates outputs that don't use the input.
4. **Build the service against the host's pin**, not only its own lock:
   `nix build <service> --no-link --no-write-lock-file --override-input
   nixpkgs github:NixOS/nixpkgs/<host rev>`. This is what `follows` will do.
   A first build can outlast a foreground timeout; run it again, because
   finished store paths are kept.
5. **Find in-flight features that touch the same unmergeable file** (a lock
   file, a sops file). Two changes to one sops file conflict on its MAC
   whatever keys they add, so one has to land first. Put that order in the
   user's steps. The running agent checks this again before the closing
   comment, because a feature can land between the draft and the run, and
   its step is then out of date.

## Secrets

- The run never reads or writes a secret. The user adds it, with a command
  that the run writes out and that never prints the value or puts it in the
  process list (`sops set --value-stdin`).
- Make that command call the service's own key generator, and pipe it through
  `jq -R .`, because `--value-stdin` wants JSON. A description such as "32
  random bytes" gets a hex key where the service wants base64, and no build
  notices: the service fails at its first start and the deploy rolls back. Try
  the command on a throwaway sops file, and start the real binary with the
  result.
- sops-nix checks at build time, not at evaluation, that each declared key
  exists in the file. So before the user adds the secret:
  - the gate is an evaluation (`nix eval --raw
    .#nixosConfigurations.<host>.config.system.build.toplevel.drvPath`);
  - a full build needs `sops.validateSopsFiles = false`, set only in the
    verification build (for example through `extendModules`), never in a
    commit;
  - the contract says so, or the run reports a missing key as a failure or
    invents a placeholder.

## Order of the user's steps

List them in the order that can't break running services, and say why where
the order matters:

1. Access policy first. A shared proxy that registers a node under a tag the
   policy doesn't know can fail to start, and it takes every other service
   behind it down.
2. Put the feature in flight, then add the secret on top of it.
3. Deploy.
4. Prove it from the user's side: log in and trigger one real result.

When the service's trunk moves after the feature was prepared, the feature still
pins the old version. Add the lock update to the steps, or the deploy ships code
without the new work. Before you repeat the steps to a user who comes back later,
check which ones are done and whether a deploy already failed.

Pushing a branch and opening a pull request in the policy repo is visible
outside the machine, so name it under "Only you can decide" and say that
"go" covers it and the merge stays with the user.

## Alerts for a new service

Check each alert rule against the service's first minutes: a "last success"
metric that starts at 0 makes an age rule true as soon as the first user
exists. Give the rule a short `for`, and record it as an Assumed default.

Read the metric's code as well as the spec's rule table. A signed value
("theirs minus ours") needs `abs()`, or the rule misses one direction.

Check that an alert can still go out when its own condition is true. An
alert about a used-up message quota that goes through the same provider
from the same address can be refused for the same reason. If so, say it in
the runbook and in the closing comment.

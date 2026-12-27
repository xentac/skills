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
   user's steps.

## Secrets

- The run never reads or writes a secret. The user adds it, with a command
  that the run writes out and that never prints the value or puts it in the
  process list (`sops set --value-stdin`).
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

Pushing a branch and opening a pull request in the policy repo is visible
outside the machine, so name it under "Only you can decide" and say that
"go" covers it and the merge stays with the user.

## Alerts for a new service

Check each alert rule against the service's first minutes: a "last success"
metric that starts at 0 makes an age rule true as soon as the first user
exists. Give the rule a short `for`, and record it as an Assumed default.

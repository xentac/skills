# Branch recipes for a jj megamerge. The model, the rules and the setup are in the `megamerge` skill.
#
# This file is a copy of the skill's branches.just. Change it there first, then copy it here.
# Needs bash, jj 0.48 or later, and just 1.51 or later. The justfile that imports it sets:
#   merge_name       the merge's bookmark, for example "megamerge"
#   branches_source  the skill's copy of this file, for `just branches-diff`
#   _promote-check   recipe, gets a revset: fails when a commit in it must not reach main
#   _promote-ready   recipe, gets a commit id: fails when that commit is not fit to be main
# A repo with its own `promote` needs no _promote recipes. It can use the helpers in _branch_lib.
# Optional, with `set allow-duplicate-recipes`:
#   _after-refresh   recipe: runs after the merge was rebuilt without conflicts, for example to push the branches

[private]
_branch_lib := "merge=" + quote(merge_name) + "\njust_here=(" + quote(just_executable()) + " --justfile " + quote(justfile()) + ")\n" + '''
    set -euo pipefail
    M="bookmarks(exact:\"$merge\")"
    # Every feat/ branch is in the merge. An agent/ branch is not, until `just adopt`.
    feats='(bookmarks(glob:"feat/*") ~ ::main)'
    die() { echo "$*" >&2; exit 1; }
    say() { echo "$*" >&2; }
    # Run a recipe that the repo's justfile sets.
    hook() { "${just_here[@]}" "$@"; }
    # Read-only query. Recipes snapshot the working copy once, at the start.
    q() { jj --ignore-working-copy --no-pager --color never log --no-graph -r "$1" -T "$2"; }
    has() { [ -n "$(q "$1" '"x"')" ]; }
    ids() { q "$1" 'commit_id ++ "\n"'; }
    sym() { printf 'bookmarks(exact:"%s")' "$1"; }
    exists() { has "$(sym "$1")"; }
    # Branch names in a revset: names <revset> [feat|agent]
    names() { q "$1" 'local_bookmarks.map(|b| b.name() ++ "\n").join("")' | grep "^${2:-feat}/" || true; }
    lines() { q "$1" '"  " ++ change_id.short(8) ++ " " ++ bookmarks ++ " " ++ description.first_line() ++ "\n"'; }
    conflicted() { q 'conflicts() & mutable()' 'change_id ++ "\n"' | sort; }
    # One line for each commit, so a new copy of a change that was divergent already shows up too.
    diverged() { q 'divergent()' 'change_id ++ "\n"' | sort; }
    ws_root() { jj --ignore-working-copy workspace root "$@"; }
    in_main() { [ "$(ws_root)" = "$(ws_root --name default)" ]; }
    main_only() { in_main || die "$1: run this in the main checkout, not in another workspace."; }
    begin() { jj --quiet util snapshot; }
    on_merge() {
        exists "$merge" || die "No $merge bookmark. Run: just refresh"
        has "@ & ($M:: ~ $M)" || die "@ is not on top of $merge. If it holds no edits, run: jj new $merge"
    }
    # Sets t, b and B to the topic, its bookmark and that bookmark's revset. The checkout decides the prefix.
    branch() {
        t=${1#feat/}; t=${t#agent/}
        git check-ref-format "refs/heads/feat/$t" || die "Not a usable branch name: $t"
        if in_main; then b="feat/$t"; else b="agent/$t"; fi
        B=$(sym "$b")
    }
    # The branch exists and its files are in this checkout.
    here() {
        local p=${b%%/*}
        has "$B & ::@ ~ ::main" || die "No branch $b in this checkout. Here: $(names "::@ ~ ::main" "$p" | paste -sd' ')"
    }
    # From here on, a failure puts the repo back. A restore covers every workspace, so it would also drop files
    # and commits that other chats made since. It stops when there are any.
    guard() {
        op=$(jj --ignore-working-copy op log --no-graph -n1 -T id)
        me=$(jj --ignore-working-copy workspace list -T 'if(target.current_working_copy(), name ++ "@")')
        before=$(conflicted); twins=$(diverged); trap undo EXIT; trap 'exit 130' INT TERM
    }
    undo() {
        local code=${1:-$?} since
        [ $code -ne 0 ] || return 0
        jj --quiet util snapshot || true
        since=$(jj --ignore-working-copy op log --no-graph -T 'id ++ " " ++ snapshot ++ " " ++ workspace_name ++ "\n"' | sed "/^$op/,\$d")
        [ -n "$since" ] || return 0
        if awk -v me="$me" '$2 == "true" || $3 != me { found = 1 } END { exit !found }' <<<"$since"; then
            say "Not undone: another chat changed files or commits in the meantime, and undoing would lose that. Look at: jj op log. Before this recipe: jj op restore ${op:0:12}"
        else
            jj --quiet op restore "$op" && say "Nothing changed."
        fi
    }
    new_conflicts() { comm -13 <(echo "$before") <(conflicted) | sed 's/.*/change_id(&)/' | paste -sd'|'; }
    # Every path must hold an edit, so that a typo does not leave a file behind.
    edited() {
        [ $# -gt 0 ] || die "Name the paths to move. Other chats may have edits in @ too."
        local p
        for p in "$@"; do [ -n "$(jj --no-pager diff --name-only -r @ -- "$p")" ] || die "No edits in @ under $p"; done
    }
    message() { [ -n "${1//[[:space:]]/}" ] || die "The commit message is empty."; }
    # Make the merge from main, which stays the first parent, and every feat/ branch. The lower branches of a
    # stack are parents too, so that the merge's parents are the list of what is in it.
    merge_parents() {
        local to=(-o main)
        ! has "$feats" || to+=(-o "$feats")
        jj --quiet rebase -s "$M" "${to[@]}"
    }
    # Rebase the feat/ branches onto main and remake the merge. Call guard first.
    rebuild() {
        local lost roots="roots(main..$feats)"
        # A parent without a branch name would silently fall out, and its files with it.
        lost="parents($M) ~ ::main ~ bookmarks(glob:\"feat/*\") ~ bookmarks(glob:\"agent/*\")"
        ! has "$lost" || die "In $merge, but on no feat/ or agent/ branch:"$'\n'"$(lines "$lost")"
        if has "$roots ~ children(main)"; then jj --quiet rebase -s "$roots" -o main; fi
        merge_parents
        # An old copy that a tag or a remote branch still shows gets rebased along, and then exists twice.
        [ -z "$(comm -13 <(echo "$twins") <(diverged))" ] || die "The rebase would make divergent changes. A tag or a remote branch still has old copies of these commits."
    }
    # Sets order to the branches of these topics, bottom-up, and range to the revset of their commits.
    promotion() {
        local x o k keyed= missing= tips=
        local -A want=()
        for x in "$@"; do branch "$x"; here; want[$b]=1; done
        for x in "${!want[@]}"; do
            k=0
            for o in $(names "(main..$(sym "$x")) ~ $(sym "$x")"); do
                [ -n "${want[$o]:-}" ] || missing+=" $o"
                k=$((k + 1))
            done
            keyed+="$k $x"$'\n'
        done
        [ -z "$missing" ] || die "promote: these branches are below the ones you named. Add them:$missing"
        mapfile -t order < <(printf '%s' "$keyed" | sort -k1,1n -k2 | awk '{ print $2 }')
        for x in "${order[@]}"; do tips+="${tips:+ | }$(sym "$x")"; done
        range="main..($tips)"
        ! has "($range) & conflicts()" || die "promote: these commits have conflicts:"$'\n'"$(lines "($range) & conflicts()")"
        ! has "($range) & description(exact:\"\")" || die "promote: these commits have no message:"$'\n'"$(lines "($range) & description(exact:\"\")")"
    }
    # Show the commits in range and ask. Returns only after a yes, with the same commits still there.
    confirm() {
        local ok reviewed
        echo; echo "These commits go to main:"; lines "$range"
        reviewed=$(ids "$range")
        while :; do
            read -rp "promote: push ${order[*]} to main? [y/N, d shows the diff] " ok || ok=
            [ "$ok" = d ] || break
            jj log --no-graph -r "$range" -p --git -T builtin_log_detailed
        done
        [ "$ok" = y ] || { echo "promote: nothing pushed."; exit 0; }
        jj --quiet util snapshot
        [ "$(ids "$range")" = "$reviewed" ] || die "promote: the branches changed while you were reading. Run it again."
    }
    # Put the branches in order in one line on main. Sets dest to the revset of the last one. Call guard first.
    line_up() {
        local x
        dest=main
        for x in "${order[@]}"; do jj --quiet rebase -b "$(sym "$x")" -o "$dest"; dest=$(sym "$x"); done
        [ -z "$(new_conflicts)" ] || die "promote: these branches conflict when they are in a line on main. Promote fewer, or stack them and fix the conflict first."
    }
'''

# Paths are relative to the folder you run this in. -i opens the diff editor, to move only some hunks of them.

# Move edits in @ into a new branch on main, or on another branch with --on <topic>
[arg("pick", long="interactive", short="i", value="-i")]
[arg("on", long="on")]
[no-cd]
[positional-arguments]
start topic message on="" pick="" *paths:
    #!/usr/bin/env bash
    {{ _branch_lib }}
    begin; if in_main; then on_merge; fi
    dest=main
    if [ -n "$3" ]; then
        branch "$3"
        if ! in_main && ! exists "$b"; then b="feat/$t"; B=$(sym "$b"); fi
        here; dest=$B
    fi
    branch "$1"; m=$2; pick=$4; shift 4
    for x in "feat/$t" "agent/$t"; do ! exists "$x" || die "start: $x exists already."; done
    message "$m"; edited "$@"
    guard
    # In the main checkout, one operation puts the commit below the merge, so the files never leave the disk.
    if in_main; then jj --quiet squash --insert-after "$dest" --insert-before "$M" -m "$m" $pick -- "$@"
    else jj --quiet squash --onto "$dest" -m "$m" $pick -- "$@"; fi
    new=$(ids "children($dest) ~ @ ~ $M ~ at_operation($op, all())")
    [ "$(grep -c . <<<"$new")" -eq 1 ] || die "start: cannot find the new commit."
    in_main || jj --quiet rebase -r @ -o "heads(parents(@) | $new)"
    [ -z "$(new_conflicts)" ] || die "start: these edits build on a branch that is not on main. Add them there (just add <topic>), or stack this one on it (--on <topic>)."
    jj --quiet bookmark create "$b" -r "$new"
    if in_main; then merge_parents; fi
    echo "start: $b has"; lines "$(sym "$b")"

# Move edits in @ into a new commit on top of a branch
[arg("pick", long="interactive", short="i", value="-i")]
[no-cd]
[positional-arguments]
add topic message pick="" *paths:
    #!/usr/bin/env bash
    {{ _branch_lib }}
    begin; if in_main; then on_merge; fi
    branch "$1"; m=$2; pick=$3; shift 3
    here; message "$m"; edited "$@"
    guard
    jj --quiet squash --insert-after "$B" -m "$m" $pick -- "$@"
    [ -z "$(new_conflicts)" ] || die "add: these edits touch lines of another branch or a later commit. Add them there instead."
    new=$(ids "children($B) & ::@ ~ @")
    [ "$(grep -c . <<<"$new")" -eq 1 ] || die "add: cannot find the new commit."
    jj --quiet bookmark set "$b" -r "$new"
    echo "add: $b now ends with"; lines "$new"

# Fold edits in @ into a branch's top commit, or into the commit with this change id
[arg("pick", long="interactive", short="i", value="-i")]
[no-cd]
[positional-arguments]
squash topic_or_change pick="" *paths:
    #!/usr/bin/env bash
    {{ _branch_lib }}
    begin; if in_main; then on_merge; fi
    arg=$1; branch "$1"; pick=$2; shift 2
    if exists "$b"; then here; into=$B
    else
        if in_main; then own="main..$feats"; else own="(main..(bookmarks(glob:\"agent/*\") & ::@)) ~ ::$M"; fi
        into=$(ids "($arg) & ($own)" 2>/dev/null) || into=
        [ "$(grep -c . <<<"$into")" -eq 1 ] || die "squash: $arg is no branch in this checkout, and no single commit on one. Branches here start with ${b%%/*}/."
    fi
    edited "$@"
    guard
    folded=$(lines "$into")
    jj --quiet squash --into "$into" -u $pick -- "$@"
    [ -z "$(new_conflicts)" ] || die "squash: these edits touch lines of another commit. Fold them into that one, or run: just add"
    echo "squash: folded into"; echo "$folded"

# Does nothing, unless the repo's justfile has its own.
_after-refresh:

# Rebase every feat/ branch onto main and rebuild the merge
refresh:
    #!/usr/bin/env bash
    {{ _branch_lib }}
    main_only refresh; begin
    busy=$(git worktree list --porcelain | sed -n 's|^branch refs/heads/\(feat/.*\)|\1|p' | paste -sd' ')
    [ -z "$busy" ] || die "refresh: a git worktree has these checked out, and a rebase would detach it: $busy"
    if ! exists "$merge"; then
        has '@ & empty() & description(exact:"")' || die "refresh: there is no $merge yet, and @ holds work. Put it on a feat/ branch first."
        jj --quiet new main -m "$merge"
        jj --quiet bookmark create "$merge" -r @
        jj --quiet new
    fi
    on_merge; guard
    rebuild
    # A conflict stays in the commits, to be fixed there.
    trap - EXIT
    if has "conflicts() & (main..$feats)"; then
        say "refresh: these commits conflict with main:"; lines "roots(conflicts() & (main..$feats))" >&2
        say "Fix each one in its own workspace, so that this checkout stays on $merge:"
        say "  mkdir -p ../.workspaces && jj workspace add ../.workspaces/fix -r <change>    # fix the files there, then: jj squash"
        say "  jj workspace forget fix && jj workspace update-stale    # back in this checkout"
        exit 1
    fi
    ! has "conflicts() & $M" || die "refresh: two branches conflict with each other. Fix the files in @, then run: jj squash --into $merge <paths>"
    ! has "conflicts() & ($M:: ~ $M) & ::@" || die "refresh: edits in @ conflict with the branches. Fix the files in @ first."
    echo "refresh: $merge is main plus:" $(names "$feats")
    loose=$(jj --no-pager diff --summary --from "$M" --to @)
    [ -z "$loose" ] || printf 'refresh: on no branch yet:\n%s\n' "$loose"
    hook _after-refresh

# Take a branch out of the merge and this checkout: rename feat/<topic> to agent/<topic>
[positional-arguments]
drop topic:
    #!/usr/bin/env bash
    {{ _branch_lib }}
    main_only drop; begin; on_merge
    branch "$1"; here
    ! exists "agent/$t" || die "drop: agent/$t exists already."
    above=$(names "($B:: ~ $B) & $feats" | paste -sd' ')
    [ -z "$above" ] || die "drop: these branches are on top of $b. Drop them first: $above"
    guard
    jj --quiet bookmark rename "$b" "agent/$t"
    rebuild
    [ -z "$(new_conflicts)" ] || die "drop: this would leave conflicts. Either edits in @ need $b (put them on a branch first), or main moved (run: just refresh)."
    echo "drop: $b is now agent/$t. To put it back: just adopt $t"

# Put a branch in the merge and this checkout: rename agent/<topic> to feat/<topic>
[positional-arguments]
adopt topic:
    #!/usr/bin/env bash
    {{ _branch_lib }}
    main_only adopt; begin; on_merge
    branch "$1"; A=$(sym "agent/$t")
    has "$A ~ ::main" || die "adopt: no agent/$t branch with commits that main lacks. There is: $(names 'bookmarks() ~ ::main' agent | paste -sd' ')"
    ! exists "$b" || die "adopt: $b exists already."
    ! has "$A & $M::" || die "adopt: agent/$t is on top of $merge. Move its commits onto main first."
    below=$(names "(main..$A) ~ $A" agent | paste -sd' ')
    [ -z "$below" ] || die "adopt: agent/$t is on top of these. Adopt them first: $below"
    fix="Fix it in its own workspace first: mkdir -p ../.workspaces && jj workspace add ../.workspaces/$t -r agent/$t"
    more="((main..$A) ~ ::$M)"
    ! has "conflicts() & $more" || die "adopt: these commits have conflicts. $fix"$'\n'"$(lines "conflicts() & $more")"
    # Old copies on a tag or a remote branch do no harm. The same change twice in the merge does.
    same=
    for c in $(q "divergent() & $more" 'change_id ++ "\n"' | sort -u); do
        ! has "change_id($c) & ::$M" || same+="${same:+ | }(change_id($c) & $more)"
    done
    [ -z "$same" ] || die "adopt: $merge or main already has other versions of these commits. To keep both, give these new change ids: jj metaedit --update-change-id <commit id>"$'\n'"$(q "$same" '"  " ++ commit_id.short() ++ " " ++ description.first_line() ++ "\n"')"
    guard
    jj --quiet bookmark rename "agent/$t" "$b"
    rebuild
    bad=$(new_conflicts)
    [ -z "$bad" ] || ! has "($bad) & (main..$feats)" || die "adopt: agent/$t conflicts with main. $fix"
    [ -z "$bad" ] || die "adopt: agent/$t conflicts with a feat/ branch or with edits in @. Stack it on that branch, or fix the conflict in the merge: jj bookmark rename agent/$t $b && just refresh"
    echo "adopt: agent/$t is now $b."

# Checks and shows the commits, asks, then puts the branches in a line on main, rebuilds the merge and pushes
# main. Anything that fails before the push puts the repo back.

# Release branches: move them onto main and push it (no topics: pick them with fzf)
[positional-arguments]
promote *topics:
    #!/usr/bin/env bash
    {{ _branch_lib }}
    main_only promote; begin; on_merge
    jj git fetch
    has 'main & main@origin' || die "promote: main here is not main on the remote. Fix the main bookmark first."
    picked=("$@")
    if [ ${#picked[@]} -eq 0 ]; then
        command -v fzf >/dev/null || die "promote: name the topics, or install fzf for the picker."
        now=$(date +%s); rows=
        for x in $(names "$feats"); do
            # Author dates survive the rebases that refresh does.
            last=$(q "main..$(sym "$x")" 'author.timestamp().format("%s") ++ "\n"' | sort -n | tail -n1)
            rows+="$(((now - last) / 86400)) ${x#feat/} $(q "$(sym "$x")" 'description.first_line()')"$'\n'
        done
        [ -n "$rows" ] || die "promote: no feat/ branches."
        mapfile -t picked < <(printf '%s' "$rows" | sort -k1,1rn -k2,2 \
            | awk '{ d = $1; t = $2; $1 = $2 = ""; printf "%-28s %4dd %s\n", t, d, $0 }' \
            | fzf --multi --no-sort --reverse --prompt 'promote> ' \
                --header 'Tab marks a branch, Enter continues. Age: days since its newest commit.' \
            | awk '{ print $1 }' || true)
        [ ${#picked[@]} -gt 0 ] || { echo "promote: nothing picked."; exit 0; }
    fi
    promotion "${picked[@]}"
    hook _promote-check "$range" || die "promote: the check of these commits failed."
    confirm
    guard
    line_up
    hook _promote-ready "$(ids "$dest")" || die "promote: the result is not fit to be main."
    jj bookmark set main -r "$dest"
    jj bookmark delete "${order[@]}"
    rebuild
    bad=$(new_conflicts)
    [ -z "$bad" ] || die "promote: this would leave conflicts in the branches that stay:"$'\n'"$(lines "$bad")"$'\n'"Stack that branch on ${order[-1]} and fix it first: jj rebase -b <branch> -o ${order[-1]}"
    jj git push -b main
    trap - EXIT
    echo "promote: on main now: ${order[*]}"
    hook _after-refresh || say "promote: main is pushed, but _after-refresh failed. Run: just refresh"

# Compare this repo's copy of the branch recipes with the megamerge skill's copy
branches-diff:
    @diff -u {{ quote(source_file()) }} {{ quote(branches_source) }} && echo "branches-diff: up to date."

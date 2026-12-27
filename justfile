# Maintenance recipes for this repo. Run `just` to list them.

# Pass recipe arguments to the scripts as $1, $2, ... so their text is never pasted into the code.
set positional-arguments

# Reads and writes snapshots/<skill>/index.tsv; shared by the snapshot recipes.
index_lib := '''
    index_header=$'file\tstored_in\tlast_checked\tversion\tupstream_last_modified'
    declare -A stored checked version lastmod

    load_index() {
      local f=$1 file s c v l
      [[ -f $f ]] || return 0
      while IFS=$'\t' read -r file s c v l; do
        [[ $file == file || -z $file ]] && continue
        stored[$file]=$s checked[$file]=$c version[$file]=$v lastmod[$file]=$l
      done <"$f"
    }

    write_index() {
      local f=$1 file
      {
        echo "$index_header"
        for file in $(printf '%s\n' "${!stored[@]}" | sort); do
          printf '%s\t%s\t%s\t%s\t%s\n' "$file" "${stored[$file]}" "${checked[$file]}" \
            "${version[$file]:--}" "${lastmod[$file]:--}"
        done
      } >"$f"
    }
'''

[private]
default:
    @just --list

# BLOCK (exit 1): added lines containing a term from the git-ignored `.private-terms` file (faction names and IDs,
# member names, local paths: one term per line, # comments), or something that looks like an API key.
# REVIEW (printed, not fatal): added lines that read like strategy, advice or preference rather than objective
# fact. A word list can only point at candidates; read every changed line yourself before publishing.
#
#   just check-private 'main..<topic>'   # one branch, before promoting it to `main`
#   just check-private                   # the working-copy change

# Check the lines and messages of every commit in a revset for private terms, before publishing
check-private revset='@':
    #!/usr/bin/env bash
    set -euo pipefail
    # Outside the pipeline, so that a revset jj can't resolve stops the check instead of passing it.
    # Each commit's own diff, plus its message: a push publishes them all, even lines that a later commit removes.
    diff=$(jj log --no-graph --no-pager --color never -r "$1" \
        -T 'indent("+", description) ++ "\n" ++ self.diff("~root:snapshots").git()')
    added=$(printf '%s\n' "$diff" | grep -E '^\+[^+]' | sed 's/^+//' || true)
    if [ -z "$added" ]; then echo "No added lines."; exit 0; fi
    status=0

    echo "== BLOCK: private terms and key-like strings"
    if [ -f .private-terms ]; then
      terms=$(grep -v -E '^\s*(#|$)' .private-terms || true)
      if [ -n "$terms" ] && hits=$(printf '%s\n' "$added" | grep -n -i -w -F -f <(printf '%s\n' "$terms")); then
        printf '%s\n' "$hits"; status=1
      fi
    else
      echo "  (no .private-terms file: create one, one term per line; it is git-ignored)"
    fi
    if hits=$(printf '%s\n' "$added" | grep -n -E '(key=|ApiKey )[A-Za-z0-9]{16}\b|\b[A-Za-z0-9]{16}\b.*\b(key|apikey)\b'); then
      printf '%s\n' "$hits"; status=1
    fi
    [ $status -eq 0 ] && echo "  none"

    echo
    echo "== REVIEW: lines that may be strategy, advice or preference (not fatal)"
    words='\b(should|shouldn.t|best|good play|we|our|us)\b'
    printf '%s\n' "$added" | grep -n -i -E "$words" || echo "  none"
    echo
    [ $status -eq 0 ] && echo "No blocking matches. Still read the full diff (jj diff) before publishing." \
      || echo "BLOCKING matches above: remove them before publishing."
    exit $status

# Fetches every source in snapshots/<skill>/sources.tsv. A file is stored in today's dated directory only if it
# differs from its newest stored copy; either way its row in snapshots/<skill>/index.tsv gets last_checked=today.
# When anything is stored, a README skeleton (files table + mechanical spec diff) is written to the dated
# directory, or printed if a README is already there. The diff narrative is left for a person/agent to write.
#
# sources.tsv: one source per line, tab-separated `file  kind  url`; '#' starts a comment. Kinds:
#   raw                store the response body as-is
#   yaml-to-json       convert a YAML body to JSON (derived copy, so consumers can query it with jq instead of
#                      needing yq)
#   html-text          visible text from the first <h1> up to <footer>, so per-deploy asset hashes and site nav
#                      don't count as changes
#   userscript-header  only the // ==UserScript== metadata block
#
# Versions come from .info.version for *.json / *.yaml specs and @version for userscript headers.
# Requires curl, jq, yq (mikefarah v4), python3.

# Fetch a skill's tracked sources into snapshots/<skill>/<YYYY-MM-DD>/
snapshot skill:
    #!/usr/bin/env bash
    set -euo pipefail
    {{ index_lib }}
    root=$PWD
    today=$(date -u +%F)

    html_text() {
      python3 -c '
    import html, re, sys
    s = sys.stdin.read()
    i = s.find("<h1")
    j = s.find("<footer", max(i, 0))
    s = s[max(i, 0) : j if j > 0 else None]
    s = re.sub(r"(?s)<(script|style)\b.*?</\1>", "", s)
    s = re.sub(r"(?i)<(br|/?(p|div|li|ul|ol|h[1-6]|tr|table|pre|section|article|dt|dd|blockquote))\b[^>]*>", "\n", s)
    s = html.unescape(re.sub(r"<[^>]+>", "", s))
    lines = [re.sub(r"[ \t]+", " ", l).strip() for l in s.splitlines()]
    print("\n".join(l for l in lines if l))
    '
    }

    spec_version() {
      case $1 in
        *.json) jq -r '.info.version // "-"' "$1" ;;
        *.yaml | *.yml) yq '.info.version // "-"' "$1" ;;
        *.user.js | *.meta.js) sed -n 's|^// @version[[:space:]]*||p' "$1" | head -1 ;;
        *) echo - ;;
      esac
    }

    spec_paths() {
      case $1 in
        *.json) jq -r '.paths // {} | keys[]' "$1" ;;
        *.yaml | *.yml) yq -o=json '.' "$1" | jq -r '.paths // {} | keys[]' ;;
      esac
    }

    skill=$1
    base=$root/snapshots/$skill
    sources=$base/sources.tsv
    index=$base/index.tsv
    [[ -f $sources ]] || { echo "no $sources" >&2; exit 1; }
    load_index "$index"

    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT
    dated=$base/$today
    changed=() unchanged=() failed=()
    declare -A url_of kind_of prev_of

    while IFS=$'\t' read -r file kind url; do
      [[ -z $file || $file == \#* ]] && continue
      url_of[$file]=$url kind_of[$file]=$kind
      if ! curl -fsSL -D "$tmp/hdr" -o "$tmp/body" "$url"; then
        echo "FAILED: $file <- $url" >&2
        failed+=("$file")
        continue
      fi
      out=$tmp/$file
      case $kind in
        raw) cp "$tmp/body" "$out" ;;
        yaml-to-json) yq -o=json '.' "$tmp/body" >"$out" ;;
        html-text) html_text <"$tmp/body" >"$out" ;;
        userscript-header) sed -n '\|// ==UserScript==|,\|// ==/UserScript==|p' "$tmp/body" >"$out" ;;
        *) echo "unknown kind '$kind' for $file" >&2; failed+=("$file"); continue ;;
      esac
      if [[ ! -s $out ]]; then
        echo "EMPTY after '$kind' processing: $file" >&2
        failed+=("$file")
        continue
      fi
      lm=$(grep -i '^last-modified:' "$tmp/hdr" | tail -1 | cut -d' ' -f2- | tr -d '\r' || true)
      prev=${stored[$file]:-}
      if [[ -n $prev && -f $base/$prev/$file ]] && cmp -s "$out" "$base/$prev/$file"; then
        unchanged+=("$file")
      else
        mkdir -p "$dated"
        cp "$out" "$dated/$file"
        prev_of[$file]=$prev
        stored[$file]=$today
        version[$file]=$(spec_version "$dated/$file")
        changed+=("$file")
      fi
      checked[$file]=$today
      lastmod[$file]=${lm:--}
    done <"$sources"

    write_index "$index"

    echo "== $skill: ${#changed[@]} stored, ${#unchanged[@]} unchanged, ${#failed[@]} failed"
    for f in "${unchanged[@]}"; do echo "unchanged: $f (stored in ${stored[$f]})"; done
    for f in "${changed[@]}"; do echo "stored:    $f -> $today/ (version ${version[$f]})"; done
    ((${#changed[@]})) || exit $((${#failed[@]} ? 1 : 0))

    skeleton() {
      local f p old new added removed
      echo "# $skill snapshot — $today"
      echo
      echo "Taken with \`just snapshot $skill\`. TODO: say why, if not routine."
      echo
      echo "## Files"
      echo
      echo "| File | Source | Kind | Version | Upstream \`Last-Modified\` |"
      echo "|---|---|---|---|---|"
      for f in "${changed[@]}"; do
        echo "| \`$f\` | \`${url_of[$f]}\` | ${kind_of[$f]} | ${version[$f]} | ${lastmod[$f]} |"
      done
      if ((${#unchanged[@]})); then
        echo
        echo "## Checked and unchanged"
        echo
        for f in "${unchanged[@]}"; do echo "- \`$f\` — still the copy in \`../${stored[$f]}/\`"; done
      fi
      for f in "${changed[@]}"; do
        p=${prev_of[$f]}
        [[ -n $p && -f $base/$p/$f ]] || continue
        case $f in *.json | *.yaml | *.yml) ;; *) continue ;; esac
        old=$(spec_version "$base/$p/$f")
        echo
        echo "## Mechanical diff: \`$f\` vs \`../$p/\`"
        echo
        echo "Version **$old → ${version[$f]}**."
        spec_paths "$base/$p/$f" | sort >"$tmp/old_paths"
        spec_paths "$dated/$f" | sort >"$tmp/new_paths"
        echo
        added=$(comm -13 "$tmp/old_paths" "$tmp/new_paths" | sed 's/.*/`&`/' | paste -sd, | sed 's/,/, /g')
        removed=$(comm -23 "$tmp/old_paths" "$tmp/new_paths" | sed 's/.*/`&`/' | paste -sd, | sed 's/,/, /g')
        echo "Added paths: ${added:-none.}"
        echo
        echo "Removed paths: ${removed:-none.}"
      done
      echo
      echo "## Diff narrative"
      echo
      echo "TODO: deprecations, renames, changed fields, new error codes — whatever matters to the skill."
    }

    if [[ -f $dated/README.md ]]; then
      echo
      echo "$dated/README.md already exists; not overwriting. Merge this in by hand:"
      echo
      skeleton
    else
      skeleton >"$dated/README.md"
      echo "wrote $dated/README.md — fill in the TODOs"
    fi
    exit $((${#failed[@]} ? 1 : 0))

# For snapshots taken manually (Cloudflare-gated pages, console measurements, pasted rules text). Omitted or empty
# fields keep their current value ('-' for a new row); last_checked defaults to stored_in for a new row.

# Add or update a skill's index.tsv row by hand
snapshot-record skill file stored_in last_checked='' version='' upstream_last_modified='':
    #!/usr/bin/env bash
    set -euo pipefail
    {{ index_lib }}
    skill=$1 file=$2
    index=$PWD/snapshots/$skill/index.tsv
    load_index "$index"
    stored[$file]=$3
    checked[$file]=${4:-${checked[$file]:-$3}}
    version[$file]=${5:-${version[$file]:--}}
    lastmod[$file]=${6:-${lastmod[$file]:--}}
    write_index "$index"
    echo "recorded $file in $index"

# ---- Branches: "Version control" in AGENTS.md has the model. Needs jj 0.48 or later. ----

# Shell helpers that the branch recipes share.
branch_lib := '''
    set -euo pipefail
    # In flight: the bookmarks that the megamerge contains. Other local bookmarks stay out until `just adopt`.
    topics='(bookmarks() & ::present(megamerge) ~ present(megamerge) ~ ::main)'
    die() { echo "$*" >&2; exit 1; }
    say() { echo "$*" >&2; }
    # Read-only query. Recipes snapshot the working copy once, at the start.
    q() { jj --ignore-working-copy --no-pager --color never log --no-graph -r "$1" -T "$2"; }
    has() { [ -n "$(q "$1" '"x"')" ]; }
    ids() { q "$1" 'commit_id ++ "\n"'; }
    sym() { printf 'bookmarks(exact:"%s")' "$1"; }
    exists() { has "$(sym "$1")"; }
    names() { q "$1" 'local_bookmarks.map(|b| b.name() ++ "\n").join("")'; }
    lines() { q "$1" '"  " ++ change_id.short(8) ++ " " ++ bookmarks ++ " " ++ description.first_line() ++ "\n"'; }
    conflicted() { q 'conflicts() & mutable()' 'change_id ++ "\n"' | sort; }
    op_now() { jj --ignore-working-copy op log --no-graph -n1 -T 'id'; }
    begin() {
        [ "$(jj workspace root)" = "$(jj workspace root --name default)" ] || die "Run this in the main checkout, not in another workspace."
        jj --quiet util snapshot
    }
    on_megamerge() {
        exists megamerge || die "No megamerge bookmark. Run: just refresh"
        has '@ & (megamerge:: ~ megamerge)' || die "@ is not on top of the megamerge. If it holds no edits, run: jj new megamerge"
    }
    in_flight() {
        has "$(sym "$1") & $topics" || die "No branch $1 in flight. In flight: $(names "$topics" | paste -sd' ')"
    }
    # From here on, a failure puts the repo back. Other chats edit files in this checkout, and a restore would
    # drop what they wrote since, so it stops when jj recorded new edits in the meantime.
    guard() { op=$(op_now); before=$(conflicted); trap undo EXIT; trap 'exit 130' INT TERM; }
    undo() {
        local code=$?
        [ $code -ne 0 ] && [ "$(op_now)" != "$op" ] || return 0
        jj --quiet util snapshot
        if [ -n "$(jj --ignore-working-copy op log --no-graph -T 'id ++ " " ++ snapshot ++ "\n"' | sed "/^$op/,\$d" | grep ' true$')" ]; then
            say "Not undone: files changed here in the meantime, and undoing would lose that. Look at: jj op log. Before this recipe: jj op restore ${op:0:12}"
        else
            jj --quiet op restore "$op" && say "Nothing changed."
        fi
    }
    new_conflicts() { comm -13 <(echo "$before") <(conflicted) | paste -sd'|'; }
    # Every path must hold an edit, so that a typo does not leave a file behind.
    edited() {
        [ $# -gt 0 ] || die "Name the paths to move. Other chats may have edits in @ too."
        local p
        for p in "$@"; do [ -n "$(jj --no-pager diff --name-only -r @ -- "$p")" ] || die "No edits in @ under $p"; done
    }
    message() { [ -n "${1//[[:space:]]/}" ] || die "The commit message is empty."; }
    # Rebase the branches in revset $1 onto main and make the megamerge from main and their tips.
    rebuild() {
        local tips roots="roots(main..($1))"
        # A parent without a bookmark would silently fall out, and its files with it.
        ! has "parents(megamerge) ~ ::main ~ $topics" || die "In the megamerge, but no bookmark points here:"$'\n'"$(lines "parents(megamerge) ~ ::main ~ $topics")"
        tips=$(names "$1" | sed 's/.*/bookmarks(exact:"&")/' | paste -sd'|')
        if has "$roots ~ children(main)"; then jj --quiet rebase -s "$roots" -o main; fi
        jj --quiet rebase -s megamerge -o "heads(main${tips:+ | $tips})"
    }
'''

# Paths are relative to the folder you run this in.

# Move edits in @ into a new branch on main: start <topic> "<message>" <paths>
[no-cd]
start topic message +paths:
    #!/usr/bin/env bash
    {{ branch_lib }}
    begin; on_megamerge
    t=$1 m=$2; shift 2
    git check-ref-format "refs/heads/$t" || die "start: not a usable branch name: $t"
    ! exists "$t" || die "start: $t exists already."
    message "$m"; edited "$@"
    guard
    # One operation, so the files never leave the disk.
    jj --quiet squash --insert-after main --insert-before megamerge -m "$m" -- "$@"
    [ -z "$(new_conflicts)" ] || die "start: these edits build on a branch that is not on main. Add them there: just add <topic>"
    new=$(ids "(parents(megamerge) & children(main)) ~ at_operation($op, all())")
    [ "$(grep -c . <<<"$new")" -eq 1 ] || die "start: cannot find the new commit."
    jj --quiet bookmark create "$t" -r "$new"
    echo "start: $t has"; lines "$new"

# Move edits in @ into a new commit on top of a branch: add <topic> "<message>" <paths>
[no-cd]
add topic message +paths:
    #!/usr/bin/env bash
    {{ branch_lib }}
    begin; on_megamerge
    t=$1 m=$2; shift 2
    in_flight "$t"; message "$m"; edited "$@"
    guard
    jj --quiet squash --insert-after "$(sym "$t")" -m "$m" -- "$@"
    [ -z "$(new_conflicts)" ] || die "add: these edits touch lines of another branch or a later commit. Add them there instead."
    new=$(ids "children($(sym "$t")) & ::@")
    [ "$(grep -c . <<<"$new")" -eq 1 ] || die "add: cannot find the new commit."
    jj --quiet bookmark set "$t" -r "$new"
    echo "add: $t now ends with"; lines "$new"

# Fold edits in @ into a branch's top commit, or into the commit with this change id
[no-cd]
squash topic_or_change +paths:
    #!/usr/bin/env bash
    {{ branch_lib }}
    begin; on_megamerge
    t=$1; shift
    if exists "$t"; then in_flight "$t"; into=$(sym "$t")
    else
        into=$(ids "($t) & main..$topics" 2>/dev/null) || into=
        [ "$(grep -c . <<<"$into")" -eq 1 ] || die "squash: $t is not a branch in flight, or one commit on one."
    fi
    edited "$@"
    guard
    into=$(q "$into" change_id)
    jj --quiet squash --into "$into" -u -- "$@"
    [ -z "$(new_conflicts)" ] || die "squash: these edits touch lines of another commit. Fold them into that one, or run: just add"
    echo "squash: folded into"; lines "$into"

# Rebase every branch in flight onto main and rebuild the megamerge (never pushes)
refresh:
    #!/usr/bin/env bash
    {{ branch_lib }}
    begin
    if ! exists megamerge; then
        has '@ & empty() & description(exact:"")' || die "refresh: there is no megamerge yet, and @ holds work. Put it on a branch first."
        jj new main -m megamerge
        jj bookmark create megamerge -r @
        jj new
        say "refresh: made an empty megamerge. Put branches in it with: just adopt <topic>"
    fi
    on_megamerge
    rebuild "$topics"
    if has "conflicts() & (main..$topics)"; then
        say "refresh: these commits conflict with main:"; lines "roots(conflicts() & (main..$topics))" >&2
        say "Fix each one in its own workspace, so that this checkout stays on the megamerge:"
        say "  mkdir -p ../.workspaces && jj workspace add ../.workspaces/skills-fix -r <change>    # fix the files there, then: jj squash"
        say "  jj workspace update-stale    # back in this checkout"
        exit 1
    fi
    ! has 'conflicts() & megamerge' || die "refresh: two branches conflict with each other. Fix the files in @, then run: jj squash --into megamerge <paths>"
    echo "refresh: the megamerge is main plus:" $(names "$topics")
    loose=$(jj --no-pager diff --summary --from megamerge --to @)
    [ -z "$loose" ] || printf 'refresh: on no branch yet:\n%s\n' "$loose"

# Take a branch out of the megamerge, which removes its files from this checkout (the branch itself stays)
drop topic:
    #!/usr/bin/env bash
    {{ branch_lib }}
    begin; on_megamerge
    in_flight "$1"; B=$(sym "$1")
    above=$(names "($B:: ~ $B) & $topics" | paste -sd' ')
    [ -z "$above" ] || die "drop: these branches are on top of $1. Drop them first: $above"
    guard
    rebuild "$topics ~ $B"
    [ -z "$(new_conflicts)" ] || die "drop: this would leave conflicts. Either edits in @ need $1 (put them on a branch first), or main moved (run: just refresh)."
    echo "drop: $1 is out of the megamerge. To put it back: just adopt $1"

# Put an existing local branch in the megamerge, on the current main
adopt topic:
    #!/usr/bin/env bash
    {{ branch_lib }}
    begin; on_megamerge
    B=$(sym "$1")
    has "$B ~ ::main ~ megamerge::" || die "adopt: no local branch $1 with commits that main lacks."
    ! has "$B & $topics" || die "adopt: $1 is in the megamerge already."
    guard
    rebuild "$topics | $B"
    [ -z "$(new_conflicts)" ] || die "adopt: $1 conflicts with main, a branch in flight, or edits in @. Fix it in its own workspace first."
    echo "adopt: $1 is in the megamerge."

# Owner only: this publishes. It checks and shows the commits, asks, then puts the branches in a line on main,
# rebuilds the megamerge and pushes main. Anything that fails before the push puts the repo back.

# Release branches: move them onto main and push it (no topics: pick them with fzf)
promote *topics:
    #!/usr/bin/env bash
    {{ branch_lib }}
    begin; on_megamerge
    jj git fetch
    has 'main & main@origin' || die "promote: main here is not main on GitHub. Fix the main bookmark first."
    picked=("$@")
    if [ ${#picked[@]} -eq 0 ]; then
        command -v fzf >/dev/null || die "promote: name the topics, or install fzf for the picker."
        rows=
        for t in $(names "$topics"); do
            rows+=$(printf '%-20s %2d commits  %s' "$t" "$(ids "main..$(sym "$t")" | wc -l)" "$(q "$(sym "$t")" 'description.first_line()')")$'\n'
        done
        [ -n "$rows" ] || die "promote: no branches in flight."
        mapfile -t picked < <(printf '%s' "$rows" | fzf --multi --no-sort --prompt 'promote> ' \
            --header 'Tab marks a branch, Enter continues.' | awk '{ print $1 }' || true)
        [ ${#picked[@]} -gt 0 ] || { echo "promote: nothing picked."; exit 0; }
    fi
    # Bottom-up: a branch comes after every branch that it is stacked on.
    declare -A want=(); keyed=; missing=; i=0
    for t in "${picked[@]}"; do in_flight "$t"; want[$t]=1; done
    for t in "${!want[@]}"; do
        k=0
        for o in $(names "(main..$(sym "$t")) ~ $(sym "$t")"); do
            [ -n "${want[$o]:-}" ] || missing+=" $o"
            k=$((k + 1))
        done
        keyed+="$k $t"$'\n'
    done
    [ -z "$missing" ] || die "promote: these branches are below the ones you named. Add them:$missing"
    mapfile -t order < <(printf '%s' "$keyed" | sort -k1,1n -k2 | awk '{ print $2 }')
    tips=; for t in "${order[@]}"; do tips+="${tips:+ | }$(sym "$t")"; done
    range="main..($tips)"
    ! has "($range) & conflicts()" || die "promote: these commits have conflicts:"$'\n'"$(lines "($range) & conflicts()")"
    ! has "($range) & description(exact:\"\")" || die "promote: these commits have no message:"$'\n'"$(lines "($range) & description(exact:\"\")")"
    {{ quote(just_executable()) }} --justfile {{ quote(justfile()) }} check-private "$range" || die "promote: the private check failed."
    echo; echo "These commits become public:"; lines "$range"
    reviewed=$(ids "$range")
    while :; do
        read -rp "promote: push ${order[*]} to the public main? [y/N, d shows the diff] " ok || ok=
        [ "$ok" = d ] || break
        jj log --no-graph -r "$range" -p --git -T builtin_log_detailed
    done
    [ "$ok" = y ] || { echo "promote: nothing pushed."; exit 0; }
    jj --quiet util snapshot
    [ "$(ids "$range")" = "$reviewed" ] || die "promote: the branches changed while you were reading. Run it again."
    guard
    dest=main
    for t in "${order[@]}"; do jj --quiet rebase -b "$(sym "$t")" -o "$dest"; dest=$(sym "$t"); done
    [ -z "$(new_conflicts)" ] || die "promote: these branches conflict when they are in a line on main. Promote fewer, or stack them and fix the conflict first."
    # A marketplace entry whose skill is still on another branch would break the plugin.
    for d in $(jj --no-pager file show -r "$dest" .claude-plugin/marketplace.json | jq -r '.plugins[].skills[]?'); do
        [ -n "$(jj --no-pager file list -r "$dest" "root:${d#./}/SKILL.md" 2>/dev/null)" ] || die "promote: marketplace.json lists $d, which is not on these branches or main."
    done
    jj bookmark set main -r "$dest"
    jj bookmark delete "${order[@]}"
    rebuild "$topics"
    bad=$(new_conflicts)
    [ -z "$bad" ] || die "promote: this would leave conflicts in the branches that stay:"$'\n'"$(lines "$bad")"$'\n'"Stack that branch on ${order[-1]} and fix it first: jj rebase -b <topic> -o ${order[-1]}"
    jj git push -b main
    trap - EXIT
    echo "promote: on main now: ${order[*]}"

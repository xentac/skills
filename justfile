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
#   just check-private 'main..feat/<topic>'   # one branch (`just promote` runs this)
#   just check-private                        # the working-copy change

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

# ---- Branches: "Version control" in AGENTS.md. The recipes come from skills/megamerge. ----

merge_name := "megamerge"
branches_source := "skills/megamerge/branches.just"

import 'branches.just'

# A push publishes every commit, so each one gets the private check.
_promote-check range: (check-private range)

# A marketplace entry whose skill is still on another branch would break the plugin.
_promote-ready rev:
    #!/usr/bin/env bash
    set -euo pipefail
    skills=$(jj --no-pager file show -r "$1" .claude-plugin/marketplace.json | jq -r '.plugins[].skills[]?')
    for d in $skills; do
        [ -n "$(jj --no-pager file list -r "$1" "root:${d#./}/SKILL.md" 2>/dev/null)" ] \
            || { echo "marketplace.json lists $d, which is not on these branches or main." >&2; exit 1; }
    done

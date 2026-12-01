#!/usr/bin/env bash
# Regenerate the Claude Code builds of two packs from github.com/cursor/plugins (MIT):
#   cursor-team-kit/            -> plugins/cursor-team-kit/
#   pstack/automations/benny/   -> plugins/benny/
# Upstream skills and agents are copied unchanged except for one inserted line after the
# frontmatter that points at the plugin's Claude Code adapter. Hand-written files live in
# overlays/<plugin>/ and are copied on top; they may not shadow upstream.
# Only plugins/cursor-team-kit/ and plugins/benny/ are ever replaced. Every other folder under
# plugins/, such as the hand-written plugins/astack/, is never touched.
# Idempotent: a second run against the same upstream commit changes nothing.
#
# Usage: bin/sync-cursor-plugins.sh [--latest | --ref <branch|tag|sha>] [--check]
#   (none)    rebuild from the commit pinned in each plugin's UPSTREAM file
#   --latest  pull the newest upstream main and pin it (same as --ref main)
#   --ref     pull this upstream ref and pin it
#   --check   build and compare only; exit 1 if the trees on disk are out of date.
# Exit codes: 0 ok, 1 drift (--check only), 2 usage or fatal error.
#             Without --latest or --ref it checks against the pinned commit, so an
#             upstream push alone never fails it.
set -euo pipefail

UPSTREAM_URL="https://github.com/cursor/plugins"
REF=""
CHECK=0
while [ "$#" -gt 0 ]; do
  case "$1" in
    --ref) [ "$#" -ge 2 ] && [ -n "$2" ] || { echo "--ref needs a value" >&2; exit 2; }; REF="$2"; shift 2 ;;
    --latest) REF="main"; shift ;;
    --check) CHECK=1; shift ;;
    -h|--help) sed -n '2,18p' "$0"; exit 0 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done

for tool in git jq diff awk; do
  command -v "$tool" >/dev/null 2>&1 || { echo "missing required tool: $tool" >&2; exit 2; }
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
REPO="$(cd "$SCRIPT_DIR/.." && pwd)"
PLUGINS="$REPO/plugins"
OVERLAYS="$REPO/overlays"
[ -d "$PLUGINS" ] || { echo "missing $PLUGINS; run this script from a checkout of the repository" >&2; exit 2; }
[ -d "$OVERLAYS" ] || { echo "missing $OVERLAYS; run this script from a checkout of the repository" >&2; exit 2; }
# The only trees this script may delete and regenerate.
GENERATED=(cursor-team-kit benny)
TMP="$(mktemp -d "${TMPDIR:-/tmp}/sync-cursor-plugins.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

# --- pick the ref: the pinned commit unless --latest or --ref asked for another ------------
if [ -z "$REF" ]; then
  pinned=""
  for plugin in "${GENERATED[@]}"; do
    f="$PLUGINS/$plugin/UPSTREAM"
    [ -f "$f" ] || { echo "no pinned commit: $f is missing; run with --latest or --ref" >&2; exit 2; }
    c="$(awk '/^commit: / { print $2 }' "$f")"
    [ -n "$c" ] || { echo "no commit line in $f" >&2; exit 2; }
    if [ -n "$pinned" ] && [ "$c" != "$pinned" ]; then
      echo "the UPSTREAM files pin different commits ($pinned, $c); run with --latest or --ref" >&2
      exit 2
    fi
    pinned="$c"
  done
  REF="$pinned"
  echo "using the pinned upstream commit; pass --latest to pull newer upstream"
fi

# --- fetch upstream: shallow, blobless, sparse --------------------------------------------
SRC="$TMP/src"
git init -q "$SRC"
git -C "$SRC" remote add origin "$UPSTREAM_URL"
git -C "$SRC" sparse-checkout set --cone cursor-team-kit pstack/automations/benny
git -C "$SRC" fetch -q --depth 1 --filter=blob:none origin "$REF"
git -C "$SRC" -c advice.detachedHead=false checkout -q FETCH_HEAD
COMMIT="$(git -C "$SRC" rev-parse HEAD)"
COMMIT_DATE="$(git -C "$SRC" log -1 --format=%cI)"
echo "upstream $UPSTREAM_URL @ $COMMIT ($COMMIT_DATE)"

# --- helpers ------------------------------------------------------------------------------
# Insert one line after a file's YAML frontmatter. Fails if the file has no frontmatter.
insert_adapter_line() {
  local file="$1" line="$2" out="$1.tmp"
  awk -v line="$line" '
    NR == 1 && $0 != "---" { bad = 1 }
    { print }
    NR > 1 && !done && $0 == "---" { print ""; print line; done = 1 }
    END { if (bad || !done) exit 3 }
  ' "$file" > "$out" || { echo "no frontmatter in $file" >&2; rm -f "$out"; exit 2; }
  mv "$out" "$file"
}

skill_line() {
  local plugin="$1"
  printf 'In Claude Code, read [the Claude Code adapter](../../docs/harness/claude-code.md) once per session before you follow this skill. It maps the Cursor names in %s to Claude Code.' "$plugin"
}

agent_line() {
  local plugin="$1"
  printf 'In Claude Code, read [the Claude Code adapter](../docs/harness/claude-code.md) once per session before you follow this agent. It maps the Cursor names in %s to Claude Code.' "$plugin"
}

# Copy overlays/<plugin>/ on top of a built tree. An overlay file may not replace an upstream file.
apply_overlay() {
  local plugin="$1" out="$2" rel
  local -a files=()
  [ -d "$OVERLAYS/$plugin" ] || { echo "missing overlay dir $OVERLAYS/$plugin" >&2; exit 2; }
  while IFS= read -r rel; do files+=("$rel"); done < <(cd "$OVERLAYS/$plugin" && find . -type f ! -name .DS_Store | sed 's|^\./||' | LC_ALL=C sort)
  for rel in "${files[@]}"; do
    if [ -e "$out/$rel" ]; then echo "overlay $plugin/$rel would shadow an upstream file" >&2; exit 2; fi
    mkdir -p "$(dirname "$out/$rel")"
    cp "$OVERLAYS/$plugin/$rel" "$out/$rel"
  done
}

write_upstream() {
  local out="$1" upstream_path="$2" overlay="$3"
  cat > "$out/UPSTREAM" <<EOF
repository: $UPSTREAM_URL
path: $upstream_path
commit: $COMMIT
commit_date: $COMMIT_DATE
license: MIT (see LICENSE, copied from upstream)
generated_by: bin/sync-cursor-plugins.sh
overlay: overlays/$overlay/

This tree is generated. Do not edit it by hand.
Edit the overlay or upstream, then rerun the script.
EOF
}

# Convert a Cursor .mdc rule into a Markdown review reference.
convert_rule() {
  local mdc="$1" md="$2" name desc
  name="$(basename "$mdc" .mdc)"
  desc="$(awk 'NR > 1 && /^---$/ { exit } /^description:/ { sub(/^description:[ ]*/, ""); print }' "$mdc")"
  {
    printf '# Review rule: %s\n\n' "$name"
    printf 'Generated from upstream `rules/%s.mdc`, which Cursor applies to every chat.\n' "$name"
    printf 'Claude Code plugins have no always-applied rules, so the review skills cite this file instead (see the adapter).\n\n'
    printf '> %s\n\n' "$desc"
    awk 'NR == 1 && /^---$/ { fm = 1; next } fm && /^---$/ { fm = 0; started = 0; next } fm { next } !started && /^$/ { next } { started = 1; sub(/^# /, "## "); print }' "$mdc"
  } > "$md"
}

# --- build cursor-team-kit ----------------------------------------------------------------
build_team_kit() {
  local up="$SRC/cursor-team-kit" out="$1/cursor-team-kit" f
  mkdir -p "$out/.claude-plugin" "$out/docs/rules"
  cp "$up/LICENSE" "$up/README.md" "$out/"
  cp -R "$up/skills" "$out/skills"
  cp -R "$up/agents" "$out/agents"
  for f in "$out"/skills/*/SKILL.md; do insert_adapter_line "$f" "$(skill_line cursor-team-kit)"; done
  for f in "$out"/agents/*.md; do insert_adapter_line "$f" "$(agent_line cursor-team-kit)"; done
  for f in "$up"/rules/*.mdc; do convert_rule "$f" "$out/docs/rules/$(basename "$f" .mdc).md"; done
  jq '{name, version, description: (.description + " Claude Code build; read docs/harness/claude-code.md."),
       author, homepage, repository, license, keywords}' \
    "$up/.cursor-plugin/plugin.json" > "$out/.claude-plugin/plugin.json"
  apply_overlay cursor-team-kit "$out"
  write_upstream "$out" cursor-team-kit cursor-team-kit
}

# --- build benny --------------------------------------------------------------------------
build_benny() {
  local up="$SRC/pstack/automations/benny" out="$1/benny" f
  mkdir -p "$out/.claude-plugin"
  cp -R "$up/." "$out/"
  cp "$SRC/pstack/LICENSE" "$out/LICENSE"
  for f in "$out"/skills/*/SKILL.md; do insert_adapter_line "$f" "$(skill_line benny)"; done
  jq '{name: "benny", version,
       description: "Slack issue triage plus reproduce-and-fix, ported from the pstack benny Cursor automations to Claude Code routines. Ships inactive; read SETUP.md.",
       author, homepage: "https://github.com/cursor/plugins/tree/main/pstack/automations/benny",
       repository, license, keywords: ["benny", "slack", "triage", "reproduce", "bug-fix", "routines"]}' \
    "$SRC/pstack/plugin.json" > "$out/.claude-plugin/plugin.json"
  apply_overlay benny "$out"
  write_upstream "$out" pstack/automations/benny benny
}

# Cone mode also checks out files that sit directly in parent folders, such as pstack/LICENSE.
for need in pstack/LICENSE pstack/plugin.json cursor-team-kit/LICENSE; do
  [ -f "$SRC/$need" ] || { echo "upstream is missing $need" >&2; exit 2; }
done
BUILD="$TMP/build"
mkdir -p "$BUILD"
build_team_kit "$BUILD"
build_benny "$BUILD"

# --- compare and install ------------------------------------------------------------------
drift=0
for plugin in "${GENERATED[@]}"; do
  case "$plugin" in
    cursor-team-kit|benny) ;;
    *) echo "refusing to replace plugins/$plugin: only cursor-team-kit and benny are generated" >&2; exit 2 ;;
  esac
  new="$BUILD/$plugin" old="$PLUGINS/$plugin"
  if [ ! -d "$old" ]; then
    count="$(find "$new" -type f | wc -l | tr -d ' ')"
    echo "$plugin: new tree, $count files"
    drift=1
  else
    # diff exits 0 for identical trees, 1 for differences, and 2 or more for trouble.
    rc=0
    report="$(diff -rq "$old" "$new")" || rc=$?
    if [ "$rc" -ge 2 ]; then
      echo "$plugin: diff failed with exit code $rc while comparing plugins/$plugin with the new build" >&2
      exit 2
    fi
    if [ "$rc" -eq 0 ]; then
      echo "$plugin: unchanged"
      continue
    fi
    drift=1
    added="$(grep -c "^Only in $new" <<<"$report" || true)"
    removed="$(grep -c "^Only in $old" <<<"$report" || true)"
    changed="$(grep -c '^Files .* differ$' <<<"$report" || true)"
    echo "$plugin: $changed changed, $added added, $removed removed"
    sed -e "s|$new|<new>|g" -e "s|$old|<old>|g" -e 's/^/  /' <<<"$report"
  fi
  if [ "$CHECK" -eq 0 ]; then
    rm -rf "$old.new"
    cp -R "$new" "$old.new"
    rm -rf "$old"
    mv "$old.new" "$old"
  fi
done

if [ "$CHECK" -eq 1 ] && [ "$drift" -eq 1 ]; then
  echo "plugin trees are out of date; rerun bin/sync-cursor-plugins.sh with the same flags, minus --check" >&2
  exit 1
fi
echo "done"

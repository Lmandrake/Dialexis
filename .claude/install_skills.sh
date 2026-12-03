#!/bin/bash
# install_skills.sh - Deliver the Dialexis skills to ~/.claude/skills/ as SYMLINKS.
#
# WHY THIS EXISTS
#   The four dialexis-* skills are auto-loaded when a Claude Code session starts inside
#   this repo. They are NOT available from any other cwd — which matters for the Slack
#   relay and for asking Dialexis questions from elsewhere. Copying them into
#   ~/.claude/skills/ would fix reach but create a second copy that silently goes stale.
#   Symlinks give reach with exactly ONE copy on disk, so drift is impossible by
#   construction rather than by discipline.
#
# WHY IT MUST BE RUN PER MACHINE
#   ~/.claude/ is machine-local and is not synced anywhere. The repo reaches other
#   machines through git; these symlinks do not travel with it. Run this once per machine
#   (and again after relocating the repo, since the links hold absolute paths).
#
# USAGE (invoking via bash always works, regardless of the exec bit)
#   bash /path/to/Dialexis/.claude/install_skills.sh
#   bash .../install_skills.sh --check     # report only, change nothing
#
#   Historically this repo lived in Google Drive, which strips the executable bit when it
#   syncs a file to another machine (run.py and viz/*.sh both lost +x that way). Since the
#   move to local disk on 2026-08-24 the exec bit is preserved, but `bash <script>` remains
#   the invocation that cannot fail.
#
# Idempotent: re-running is a no-op. Never clobbers a real directory or a link that
# already points somewhere else — it reports and exits nonzero so you can look.

set -u

SKILLS="dialexis-access dialexis-architecture dialexis-ingestion dialexis-kairos"
DST="$HOME/.claude/skills"
CHECK_ONLY=0
[ "${1:-}" = "--check" ] && CHECK_ONLY=1

# Resolve this script's own directory, then the skills dir beside it. Anchoring to
# $0 (not $PWD) means the script works from any cwd.
here=$(cd "$(dirname "$0")" && pwd)
SRC="$here/skills"

# No path aliasing needed: the repo lives at ~/dev/Dialexis, which resolves to the
# same absolute path on every machine. (This used to rewrite "~/My Drive" and
# "~/Google Drive/My Drive" to the stable "~/GDrive" alias, because Drive's mount root
# differed per machine and a baked-in absolute path would dangle on the next one.)

if [ ! -d "$SRC" ]; then
  echo "ERROR: skills dir not found at $SRC" >&2
  exit 1
fi

echo "source : $SRC"
echo "target : $DST"
[ "$CHECK_ONLY" = 1 ] && echo "(--check: reporting only)"
echo

[ "$CHECK_ONLY" = 1 ] || mkdir -p "$DST"

rc=0
for s in $SKILLS; do
  want="$SRC/$s"
  link="$DST/$s"
  printf '  %-24s ' "$s"

  if [ ! -d "$want" ]; then
    echo "ERROR: missing in repo ($want)"; rc=1; continue
  fi

  if [ -L "$link" ]; then
    cur=$(readlink "$link")
    if [ "$cur" = "$want" ]; then
      echo "ok (already linked)"
    elif [ "$(cd -P "$link" 2>/dev/null && pwd)" = "$(cd -P "$want" 2>/dev/null && pwd)" ]; then
      echo "ok (linked via a different but equivalent path: $cur)"
    else
      echo "CONFLICT: link points elsewhere -> $cur (leaving alone)"; rc=1
    fi
    continue
  fi

  if [ -e "$link" ]; then
    echo "CONFLICT: a real file/dir already exists there (leaving alone)"; rc=1
    continue
  fi

  if [ "$CHECK_ONLY" = 1 ]; then
    echo "MISSING (would link)"; rc=1
  else
    ln -s "$want" "$link" && echo "linked" || { echo "FAILED"; rc=1; }
  fi
done

echo
if [ "$rc" = 0 ]; then
  echo "All four Dialexis skills are delivered as symlinks - one copy, cannot go stale."
else
  echo "Finished with issues (see above). Nothing was overwritten."
fi
exit $rc

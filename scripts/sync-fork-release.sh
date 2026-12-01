#!/bin/sh
set -eu

case "${1:---check}" in
  --check|--apply) mode="${1:---check}" ;;
  *) echo 'Usage: sh scripts/sync-fork-release.sh [--check | --apply] [release-tag]' >&2; exit 2 ;;
esac
if [ "$#" -gt 2 ]; then
  echo 'Usage: sh scripts/sync-fork-release.sh [--check | --apply] [release-tag]' >&2
  exit 2
fi

cd "$(git rev-parse --show-toplevel)"
upstream="${DS_BOT_UPSTREAM:-https://github.com/Fei-Craft/DS-Bot.git}"
if [ "$mode" = --apply ]; then
  branch="$(git branch --show-current)"
  case "$branch" in
    feat/*|fix/*|chore/*) ;;
    *) echo 'Switch to a feature, fix, or chore branch before applying.' >&2; exit 1 ;;
  esac
  if [ -n "$(git status --porcelain)" ] || git rev-parse -q --verify MERGE_HEAD >/dev/null; then
    echo 'Finish or abort the current work and clean the worktree before applying.' >&2
    exit 1
  fi
fi

if [ "$#" -eq 2 ]; then
  release="$2"
else
  release_json="$(curl --fail --silent --show-error --max-time 20 https://api.github.com/repos/Fei-Craft/DS-Bot/releases/latest)"
  release="$(printf '%s' "$release_json" | node -e '
    const release = JSON.parse(require("node:fs").readFileSync(0, "utf8"))
    if (!release.tag_name || release.draft || release.prerelease) process.exit(1)
    process.stdout.write(release.tag_name)
  ')"
fi
release_ref="refs/tags/$release"
if [ -z "$release" ] || ! git check-ref-format "$release_ref"; then
  echo 'Supply a valid upstream release tag, for example v0.4.3.' >&2
  exit 2
fi

if [ "$(git rev-parse --is-shallow-repository)" = true ]; then
  git fetch --unshallow --no-tags "$upstream" "$release_ref"
else
  git fetch --no-tags "$upstream" "$release_ref"
fi
upstream_sha="$(git rev-parse 'FETCH_HEAD^{commit}')"
printf 'Upstream release %s resolves to %s\n' "$release" "$upstream_sha"
if git merge-base --is-ancestor "$upstream_sha" HEAD; then
  echo "Already contains release $release"
  exit 0
fi
if ! git merge-base HEAD "$upstream_sha" >/dev/null; then
  echo 'No common history found. Use a full clone of the fork.' >&2
  exit 1
fi
git log --oneline -8 "HEAD..$upstream_sha"
printf 'Upstream commits to integrate: %s\n' "$(git rev-list --count "HEAD..$upstream_sha")"

if [ "$mode" = --check ]; then
  if git merge-tree --write-tree HEAD "$upstream_sha"; then
    printf "Merge preview passed. Run with --apply %s to merge and validate the same release.\n" "$release"
  else
    echo 'Merge preview found conflicts. Review the paths above before applying.' >&2
    exit 1
  fi
  exit 0
fi

if ! git merge --no-ff --no-commit "$upstream_sha"; then
  git rev-parse --verify MERGE_HEAD >/dev/null
  for generated in ds-bot/client.js ds-bot/office.js ds-bot/link.js ds-bot/src/shared/release-notes-generated.js; do
    if git ls-files --unmerged -- "$generated" | grep -q . && git cat-file -e "$upstream_sha:$generated"; then
      git checkout --theirs -- "$generated"
      git add -- "$generated"
    fi
  done
  conflicts="$(git diff --name-only --diff-filter=U)"
  if [ -n "$conflicts" ]; then
    printf 'Resolve these conflicts before building, or run git merge --abort:\n%s\n' "$conflicts" >&2
    exit 1
  fi
fi

trap 'echo "Merge is pending. Review git status before committing or aborting." >&2' EXIT
(
  cd ds-bot
  npm ci --no-fund --no-audit
  npm ci --prefix ../link --no-fund --no-audit
  npm run harness
  npm run build
  node scripts/build-client.mjs --check
  node --import ./test/harness-resolve.mjs --test --test-timeout=120000 --test-force-exit test/scoped-tools-creation.test.js test/group-goal.test.js
  npm run lint
)
git add -- ds-bot/client.js ds-bot/office.js ds-bot/link.js ds-bot/src/shared/release-notes-generated.js
git diff --cached --check
trap - EXIT
echo 'Validation passed. Review git diff --cached, then complete with git commit --no-edit.'

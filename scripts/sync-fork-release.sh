#!/bin/sh
set -eu

mode="${1:---check}"
case "$mode:$#" in
  --check:0|--check:1|--check:2|--apply:3) ;;
  *) echo 'Usage: sh scripts/sync-fork-release.sh [--check [release-tag] | --apply <release-tag> <full-commit-sha>]' >&2; exit 2 ;;
esac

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

if [ "$#" -ge 2 ]; then
  release="$(node scripts/official-release.mjs bot "$2")"
else
  release="$(node scripts/official-release.mjs bot)"
fi
release_ref="refs/tags/$release"

if [ "$(git rev-parse --is-shallow-repository)" = true ]; then
  git fetch --unshallow --no-tags "$upstream" "$release_ref"
else
  git fetch --no-tags "$upstream" "$release_ref"
fi
upstream_sha="$(git rev-parse 'FETCH_HEAD^{commit}')"
if [ "$mode" = --apply ] && [ "$3" != "$upstream_sha" ]; then
  echo "Release $release now resolves to $upstream_sha. Rerun --check before applying." >&2
  exit 1
fi
printf 'Upstream release %s resolves to %s\n' "$release" "$upstream_sha"
dshVersionAt() {
  manifest="$1:app/package.json"
  if git cat-file -e "$manifest" 2>/dev/null; then
    git show "$manifest" | node --input-type=commonjs -e '
      const pkg = JSON.parse(require("node:fs").readFileSync(0, "utf8"))
      process.stdout.write(pkg.dependencies?.["@deepseek-ai/dsh"] ?? "undeclared")
    '
  else
    printf '%s' 'undeclared'
  fi
}
printf 'Desktop DSH version: %s -> %s\n' "$(dshVersionAt HEAD)" "$(dshVersionAt "$upstream_sha")"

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
    printf "Merge preview passed. Run with --apply %s %s to merge and validate the same release.\n" "$release" "$upstream_sha"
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
  npm test
  npm run lint
)
git add -- ds-bot/client.js ds-bot/office.js ds-bot/link.js ds-bot/src/shared/release-notes-generated.js
git diff --cached --check
trap - EXIT
echo 'Validation passed. Review git diff --cached, then complete with git commit --no-edit.'

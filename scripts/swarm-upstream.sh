#!/bin/sh
set -eu

mode="${1:---check}"
case "$mode:$#" in
  --check:0|--check:1|--check:2|--install-spec:1|--pin:3) ;;
  *) echo 'Usage: sh scripts/swarm-upstream.sh [--check [release-tag] | --install-spec | --pin <release-tag> <full-commit-sha>]' >&2; exit 2 ;;
esac

cd "$(git rev-parse --show-toplevel)"
lock=scripts/swarm-upstream.rev
IFS= read -r pinned < "$lock"
printf '%s\n' "$pinned" | grep -Eq '^[0-9a-f]{40}$' || { echo "Invalid commit in $lock" >&2; exit 1; }

if [ "$mode" = --install-spec ]; then
  printf 'github:ase-sketch/dsh-agent-swarm#%s\n' "$pinned"
  exit 0
fi

printf 'Pinned swarm commit: %s\n' "$pinned"
if [ "$#" -ge 2 ]; then
  release="$(node scripts/official-release.mjs swarm "$2")"
else
  if release="$(node scripts/official-release.mjs swarm)"; then
    :
  else
    result=$?
    if [ "$result" -eq 3 ]; then
      echo 'Swarm upgrade blocked. Keeping the existing pin.'
      exit 0
    fi
    exit "$result"
  fi
fi

upstream="${DS_BOT_SWARM_UPSTREAM:-https://github.com/ase-sketch/dsh-agent-swarm.git}"
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT
git init --quiet --bare "$scratch"
git -C "$scratch" fetch --quiet --no-tags "$upstream" "refs/tags/$release"
target="$(git -C "$scratch" rev-parse 'FETCH_HEAD^{commit}')"
if [ "$mode" = --pin ] && [ "$3" != "$target" ]; then
  echo "Release $release now resolves to $target. Rerun --check before pinning." >&2
  exit 1
fi
printf 'Swarm release: %s (%s)\n' "$release" "$target"
if [ "$mode" = --check ] && [ "$target" = "$pinned" ]; then
  echo 'No changes for the selected release.'
  exit 0
fi

git -C "$scratch" show "$target:package.json" | node --input-type=commonjs -e '
const pkg = JSON.parse(require("node:fs").readFileSync(0, "utf8"))
const deps = { ...pkg.devDependencies, ...pkg.dependencies, ...pkg.peerDependencies }
console.log("Candidate package version:", pkg.version ?? "(unknown)")
console.log("Candidate DSH tools / subagent:", deps["@deepseek-ai/dsh-tools"] ?? "(undeclared)", "/", deps["@deepseek-ai/dsh-subagent"] ?? "(undeclared)")
'
if git -C "$scratch" cat-file -e "$pinned^{commit}" 2>/dev/null; then
  git -C "$scratch" log --format='%h %cI %s' "$pinned..$target"
  git -C "$scratch" diff --stat "$pinned" "$target"
else
  echo 'The former pin is outside the selected tag history. Review the comparison before switching.'
fi
printf 'Compare: https://github.com/ase-sketch/dsh-agent-swarm/compare/%s...%s\n' "$pinned" "$target"

if [ "$mode" = --pin ]; then
  printf '%s\n%s\n' "$target" "$release" > "$scratch/pin"
  install -m 644 "$scratch/pin" "$lock"
  echo "Updated $lock. Validate the candidate in a test profile before committing."
else
  printf 'To select this candidate: sh scripts/swarm-upstream.sh --pin %s %s\n' "$release" "$target"
fi

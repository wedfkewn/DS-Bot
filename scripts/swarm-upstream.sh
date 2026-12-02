#!/bin/sh
set -eu

usage() {
  echo 'Usage: sh scripts/swarm-upstream.sh [--check | --install-spec | --pin <full-commit-sha> | --pack]' >&2
  exit 2
}

mode="${1:---check}"
case "$mode:$#" in
  --check:0|--check:1|--install-spec:1|--pin:2|--pack:1) ;;
  *) usage ;;
esac

valid_sha() {
  printf '%s\n' "$1" | grep -Eq '^[0-9a-f]{40}$'
}

cd "$(git rev-parse --show-toplevel)"
lock=scripts/swarm-upstream.rev
pinned="$(cat "$lock")"
valid_sha "$pinned" || { echo "Invalid commit in $lock" >&2; exit 1; }

if [ "$mode" = --install-spec ]; then
  printf 'github:ase-sketch/dsh-agent-swarm#%s\n' "$pinned"
  exit 0
fi
if [ "$mode" = --pin ]; then
  valid_sha "$2" || usage
fi

upstream="${DS_BOT_SWARM_UPSTREAM:-https://github.com/ase-sketch/dsh-agent-swarm.git}"
cache="$(mktemp -d)"
trap 'rm -rf "$cache"' 0
git clone --quiet --bare -- "$upstream" "$cache"
if [ "$mode" = --pack ]; then
  root="$PWD"
  spec="vendor/dsh-agent-swarm-$pinned.tgz"
  mkdir "$cache/source"
  git --git-dir="$cache" archive --output="$cache/source.tar" "$pinned"
  tar -xf "$cache/source.tar" -C "$cache/source"
  (
    cd "$cache/source"
    pnpm install --frozen-lockfile
    pnpm run build
    archive="$(npm pack --ignore-scripts --silent)"
    mv "$archive" "$root/app/$spec"
  )
  npm pkg set --prefix app "dependencies.dsh-agent-swarm=file:$spec"
  npm install --prefix app --package-lock-only --ignore-scripts --no-audit --no-fund
  exit 0
fi

tip="$(git -C "$cache" rev-parse 'HEAD^{commit}')"
target="$tip"
if [ "$mode" = --pin ]; then target="$2"; fi
if ! git -C "$cache" merge-base --is-ancestor "$pinned" "$target" ||
   ! git -C "$cache" merge-base --is-ancestor "$target" "$tip"; then
  echo 'Target must include the current pin and belong to the upstream default branch. Review the histories before changing the pin.' >&2
  exit 1
fi

printf 'Pinned commit: %s\n' "$pinned"
git -C "$cache" show --no-patch --format='Upstream default branch: %H%nCommitted: %cI%nSubject: %s' "$tip"

if [ "$target" = "$pinned" ]; then
  echo 'No changes for the selected commit.'
  exit 0
fi

git -C "$cache" show "$target:package.json" | node -e '
const pkg = JSON.parse(require("node:fs").readFileSync(0, "utf8"))
const deps = { ...pkg.devDependencies, ...pkg.dependencies, ...pkg.peerDependencies }
console.log("Candidate package version:", pkg.version ?? "(unknown)")
console.log("Candidate DSH tools / subagent:", deps["@deepseek-ai/dsh-tools"] ?? "(undeclared)", "/", deps["@deepseek-ai/dsh-subagent"] ?? "(undeclared)")
'
git -C "$cache" log --format='%h %cI %s' "$pinned..$target"
git -C "$cache" diff --stat "$pinned" "$target"
printf 'Compare: https://github.com/ase-sketch/dsh-agent-swarm/compare/%s...%s\n' "$pinned" "$target"

if [ "$mode" = --pin ]; then
  printf '%s\n' "$target" > "$lock"
  echo "Updated $lock. Validate against DS-Bot before committing."
else
  printf 'Review, then select this candidate with: sh scripts/swarm-upstream.sh --pin %s\n' "$target"
fi

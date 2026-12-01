#!/usr/bin/env bash
set -euo pipefail

root="$(git -C "$(dirname "$0")" rev-parse --show-toplevel)"
version="$(node -p "require(process.argv[1]).version" "$root/app/package.json")"
pkgrel="${1:-1}"
[[ "$pkgrel" =~ ^[1-9][0-9]*$ ]] || { echo 'Package release must be a positive integer.' >&2; exit 2; }
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo 'Build from a stable application version.' >&2; exit 2; }
[[ "$(uname -m)" == x86_64 ]] || { echo 'Build on an x86_64 Linux host.' >&2; exit 2; }

out="$root/app/dist-pack/arch"
if [[ "${DS_BOT_REUSE_LINUX_BUILD:-0}" != 1 ]]; then
  (cd "$root/app" && npm ci --no-audit --no-fund && npm run dist -- --linux dir --x64)
fi
app="$root/app/dist-pack/linux-unpacked"
[[ -x "$app/dsbot" && -f "$app/chrome-sandbox" && -f "$app/resources/app/assets/icon.png" ]]
mkdir -p "$out"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
bundle="$stage/ds-bot-swarm"
mkdir -p "$bundle"
cp -a "$app/." "$bundle/"
install -Dm755 "$root/packaging/arch/dsbot" "$bundle/scripts/dsbot"
install -Dm644 "$root/packaging/arch/ds-bot-swarm.desktop" "$bundle/scripts/ds-bot-swarm.desktop"
install -Dm644 "$root/NOTICE" "$bundle/scripts/NOTICE"
install -Dm644 "$root/LICENSE" "$bundle/scripts/LICENSE"
name="ds-bot-swarm-$version-$pkgrel-linux-x86_64.tar.zst"
tar -C "$stage" --owner=0 --group=0 --numeric-owner -cf - ds-bot-swarm | zstd -q -T2 -10 -o "$out/$name.tmp" -f
mv "$out/$name.tmp" "$out/$name"
sha="$(sha256sum "$out/$name" | cut -d ' ' -f1)"
sed -e "s/@VERSION@/$version/g" -e "s/@RELEASE@/$pkgrel/g" -e "s/@SHA256@/$sha/g" \
  "$root/packaging/arch/PKGBUILD.in" > "$out/PKGBUILD"
printf '%s  %s\n' "$sha" "$name" > "$out/SHA256SUMS"
if command -v makepkg >/dev/null; then
  (cd "$out" && makepkg --printsrcinfo > .SRCINFO)
fi
printf 'Binary source and Arch recipe: %s\n' "$out"

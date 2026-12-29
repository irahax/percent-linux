#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
FISH_CONFIG="$ROOT_DIR/system/etc/fish/conf.d/percent-starship.fish"
STARSHIP_CONFIG="$ROOT_DIR/system/etc/percent/starship.toml"
BUILDER="$ROOT_DIR/scripts/build-rootfs.sh"

for file in "$FISH_CONFIG" "$STARSHIP_CONFIG"; do
  [[ -s "$file" ]] || { echo "Missing terminal config: $file" >&2; exit 1; }
done

grep -Fq 'starship init fish | source' "$FISH_CONFIG"
grep -Fq 'STARSHIP_CONFIG /etc/percent/starship.toml' "$FISH_CONFIG"
grep -Fq 'palette = "percent"' "$STARSHIP_CONFIG"
grep -Fq 'success_symbol = "[Ꙥ ](bold fg:dir_fg)"' "$STARSHIP_CONFIG"
grep -Fq 'error_symbol = "[Ꙥ ](bold fg:crimson)' "$STARSHIP_CONFIG"
grep -Fq 'format = """' "$STARSHIP_CONFIG"
grep -Fq '$directory$git_branch$cmd_duration' "$STARSHIP_CONFIG"
grep -Fq 'system/etc/percent/starship.toml' "$BUILDER"
grep -Fq 'system/etc/fish/conf.d/percent-starship.fish' "$BUILDER"

echo "Percent Fish/Starship configuration checks passed."

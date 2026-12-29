#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
FISH_CONFIG="$ROOT_DIR/system/etc/fish/conf.d/percent-starship.fish"
STARSHIP_CONFIG="$ROOT_DIR/system/etc/percent/starship.toml"
BUILDER="$ROOT_DIR/scripts/build-rootfs.sh"
DOC="$ROOT_DIR/docs/BASE-SYSTEM.md"

for file in "$FISH_CONFIG" "$STARSHIP_CONFIG" "$DOC"; do
  [[ -s "$file" ]] || { echo "Missing terminal config or documentation: $file" >&2; exit 1; }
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

# Guard against escaped "\\n" sequences replacing Markdown line breaks.
grep -Fq '## Fish and terminal prompt' "$DOC"
if grep -Fq '\\n' "$DOC"; then
  echo "Terminal prompt documentation contains literal \\n sequences." >&2
  exit 1
fi

echo "Percent Fish/Starship configuration and documentation checks passed."

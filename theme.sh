#!/usr/bin/env bash
# Switch the shared theme on macOS/Linux: Neovim, herdr and Ghostty.
# Windows uses windows/theme.ps1.
#
#   theme list
#   theme rose-pine
#   theme gruvbox
#   theme current
#
# The chosen name is stored in ~/.config/theme. Neovim reads it at startup,
# herdr's [theme] name is updated in place, and the Ghostty theme line is
# rewritten. Starship uses ANSI colors, so it follows the terminal for free.
set -euo pipefail

CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
THEME_FILE="$CONFIG_DIR/theme"
HERDR_CONFIG="$CONFIG_DIR/herdr/config.toml"
GHOSTTY_CONFIG="$CONFIG_DIR/ghostty/config"

# name|herdr theme|Ghostty theme
THEMES='rose-pine|rose-pine|Rose Pine
gruvbox|gruvbox|Gruvbox Dark Hard'

current_theme() {
    local n
    if [ -f "$THEME_FILE" ]; then
        n=$(head -n1 "$THEME_FILE" | tr -d '[:space:]')
        case "$n" in
            rose-pine|gruvbox) printf '%s\n' "$n"; return 0 ;;
        esac
    fi
    printf 'rose-pine\n'
}

list_themes() {
    local current name rest
    current=$(current_theme)
    echo 'Themes:'
    while IFS='|' read -r name rest; do
        if [ "$name" = "$current" ]; then
            echo "  * $name"
        else
            echo "    $name"
        fi
    done <<< "$THEMES"
}

usage() {
    cat <<'EOF'
Usage:
  theme list        show available themes
  theme <name>      switch everywhere (same as: theme set <name>)
  theme current     print the active theme
EOF
}

# Prints "herdr|ghostty" for a theme name, or nothing if unknown.
theme_entry() {
    local name="$1" n h g
    while IFS='|' read -r n h g; do
        if [ "$n" = "$name" ]; then
            printf '%s|%s\n' "$h" "$g"
            return 0
        fi
    done <<< "$THEMES"
    return 1
}

set_herdr() {
    local target="$1" tmp
    if [ ! -f "$HERDR_CONFIG" ]; then
        echo "  herdr: config not found, skipped ($HERDR_CONFIG)"
        return
    fi
    tmp=$(mktemp)
    awk -v target="$target" '
        BEGIN { in_theme = 0; have_theme = 0; wrote = 0 }
        /^[[:space:]]*\[theme\][[:space:]]*$/ {
            in_theme = 1; have_theme = 1; print; next
        }
        in_theme && /^[[:space:]]*\[/ {
            if (!wrote) { print "name = \"" target "\""; wrote = 1 }
            in_theme = 0
        }
        in_theme && /^[[:space:]]*name[[:space:]]*=/ {
            if (!wrote) { print "name = \"" target "\""; wrote = 1 }
            next
        }
        { print }
        END {
            if (in_theme && !wrote) print "name = \"" target "\""
            if (!have_theme) { print ""; print "[theme]"; print "name = \"" target "\"" }
        }
    ' "$HERDR_CONFIG" > "$tmp"
    mv "$tmp" "$HERDR_CONFIG"
    if command -v herdr >/dev/null 2>&1; then
        herdr server reload-config >/dev/null 2>&1 || true
    fi
}

set_ghostty() {
    local target="$1"
    if [ ! -f "$GHOSTTY_CONFIG" ]; then
        echo "  ghostty: config not found, skipped ($GHOSTTY_CONFIG)"
        return
    fi
    if grep -qE '^[[:space:]]*theme[[:space:]]*=' "$GHOSTTY_CONFIG"; then
        sed -i.bak "s|^[[:space:]]*theme[[:space:]]*=.*|theme = $target|" "$GHOSTTY_CONFIG"
        rm -f "$GHOSTTY_CONFIG.bak"
    else
        printf '\ntheme = %s\n' "$target" >> "$GHOSTTY_CONFIG"
    fi
}

cmd="${1:-list}"
case "$cmd" in
    list|ls)      list_themes; echo; usage; exit 0 ;;
    current|show) current_theme; exit 0 ;;
    help|-h|--help) usage; exit 0 ;;
    set|use)
        cmd="${2:-}"
        if [ -z "$cmd" ]; then usage; exit 1; fi
        ;;
esac

entry=$(theme_entry "$cmd" || true)
if [ -z "$entry" ]; then
    echo "Unknown theme: $cmd" >&2
    echo
    list_themes
    exit 1
fi
herdr_theme="${entry%%|*}"
ghostty_theme="${entry#*|}"

mkdir -p "$(dirname "$THEME_FILE")"
printf '%s\n' "$cmd" > "$THEME_FILE"
set_ghostty "$ghostty_theme"
set_herdr "$herdr_theme"

echo "Theme: $cmd"
echo "  Ghostty : $ghostty_theme (open a new terminal)"
echo "  herdr   : $herdr_theme"
echo "  Neovim  : restart nvim (it reads ~/.config/theme at startup)"

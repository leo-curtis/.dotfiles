#!/bin/bash
# Reverse bootstrap.sh on macOS/Linux using the manifest it wrote.
# Windows uses windows/teardown.ps1.
#
#   ./teardown.sh               remove configs, plugins, fonts, theme switcher, mise tools
#   ./teardown.sh --what-if     show what would happen, change nothing
#   ./teardown.sh --keep-packages
#   ./teardown.sh --purge       also delete the state dir (manifest, logs)
#
# System packages installed through apt/pacman/brew are NOT removed: they are
# system-wide and other things may depend on them. Remove those yourself.

set -u

DOTFILES_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles"
MANIFEST="$STATE_DIR/manifest.tsv"
THEME_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/theme"
export PATH="$HOME/.local/bin:$PATH"

WHATIF=0
KEEP_PACKAGES=0
PURGE=0

usage() {
    cat <<'EOF'
Usage: teardown.sh [options]

  -n, --what-if        show what would be removed, change nothing
      --keep-packages  keep mise and its tools
      --purge          also delete the dotfiles state dir
  -h, --help           this help
EOF
}

for arg in "$@"; do
    case "$arg" in
        -n|--what-if|--dry-run) WHATIF=1 ;;
        --keep-packages) KEEP_PACKAGES=1 ;;
        --purge) PURGE=1 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "unknown option: $arg" >&2; usage; exit 1 ;;
    esac
done

log() { printf '\033[1;36m==> %s\033[0m\n' "$*"; }

remove_path() {
    if [ "$WHATIF" = 1 ]; then
        log "would remove $1"
    else
        rm -rf -- "$1"
        log "removed $1"
    fi
}

restore_path() {
    local backup="$1" dest="$2"
    if [ "$WHATIF" = 1 ]; then
        log "would restore $dest from $backup"
    else
        mv -f -- "$backup" "$dest"
        log "restored $dest"
    fi
}

# Build the reversal plan: newest manifest entry per destination wins, and the
# newest non-empty backup for that destination is kept. Portable awk (no tac,
# no associative arrays) so macOS bash 3.2 works.
PLAN=""
if [ -f "$MANIFEST" ]; then
    PLAN=$(awk -F'\t' '
        { lines[NR] = $0 }
        END {
            for (i = NR; i >= 1; i--) {
                split(lines[i], f, "\t")
                d = f[2]
                if (!(d in seen)) {
                    seen[d] = 1
                    order[++n] = d
                    kind[d] = f[1]
                    backup[d] = "-"
                }
                if (f[3] != "-" && backup[d] == "-") backup[d] = f[3]
            }
            for (i = 1; i <= n; i++) {
                d = order[i]
                print kind[d] "\t" d "\t" backup[d]
            }
        }' "$MANIFEST")
else
    log "No manifest at $MANIFEST (configs already torn down?)"
fi

if [ -n "$PLAN" ]; then
    printf '%s\n' "$PLAN" | while IFS=$'\t' read -r kind dest backup; do
        [ -n "${dest:-}" ] || continue
        case "$kind" in
            link)
                if [ -L "$dest" ]; then
                    remove_path "$dest"
                elif [ -e "$dest" ]; then
                    log "skipped $dest (not a symlink)"
                fi
                ;;
            file|bin|dir|font)
                if [ -e "$dest" ] || [ -L "$dest" ]; then
                    remove_path "$dest"
                fi
                ;;
            *)
                log "unknown manifest kind '$kind' for $dest"
                ;;
        esac
        if [ "$backup" != "-" ] && [ -e "$backup" ]; then
            restore_path "$backup" "$dest"
        fi
    done
fi

if [ "$WHATIF" = 0 ]; then
    fc-cache -f >/dev/null 2>&1 || true
fi

if [ -f "$THEME_FILE" ]; then
    remove_path "$THEME_FILE"
fi

if [ "$KEEP_PACKAGES" = 0 ]; then
    if command -v mise >/dev/null 2>&1; then
        if [ "$WHATIF" = 1 ]; then
            log "would run mise implode --yes"
        else
            log "mise implode --yes"
            mise implode --yes
        fi
    fi
fi

if [ "$PURGE" = 1 ]; then
    remove_path "$STATE_DIR"
elif [ "$WHATIF" = 0 ]; then
    : > "$MANIFEST"
    log "Manifest cleared (state kept at $STATE_DIR)"
fi

echo
log "Done. Open a new terminal."

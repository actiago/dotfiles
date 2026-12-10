#!/usr/bin/env bash
#
# clip.sh - copy stdin to the system clipboard, whatever the session provides.
#
# Used by the tmux copy-mode bindings (`copy-pipe-and-cancel "~/.tmux/scripts/clip.sh"`).
# Order of preference: Wayland (wl-copy), X11 (xsel, then xclip), macOS (pbcopy).
# A backend that fails (e.g. wl-copy present but no compositor socket) falls
# through to the next one instead of silently dropping the selection.

set -u

payload="$(mktemp "${TMPDIR:-/tmp}/tmux-clip.XXXXXXXX")" || exit 1
trap 'rm -f "$payload"' EXIT INT TERM

cat > "$payload"

[ -s "$payload" ] || exit 0

has() { command -v "$1" >/dev/null 2>&1; }

if [ -n "${WAYLAND_DISPLAY:-}" ] && has wl-copy; then
  wl-copy < "$payload" && exit 0
fi

if has xsel && xsel --clipboard --input < "$payload" >/dev/null 2>&1; then
  exit 0
fi

if has xclip && xclip -selection clipboard < "$payload" >/dev/null 2>&1; then
  exit 0
fi

if has pbcopy && pbcopy < "$payload" >/dev/null 2>&1; then
  exit 0
fi

echo "clip.sh: nenhum backend de clipboard funcionou (teste wl-copy, xsel, xclip)" >&2
exit 1

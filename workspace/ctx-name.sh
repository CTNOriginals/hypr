#!/usr/bin/env bash
# Asks for a name for context $1 and stores it for waybar.
# An empty name clears it. Names live in $XDG_RUNTIME_DIR, so they are gone after logout.

ctx="$1"
file="$XDG_RUNTIME_DIR/hypr-ctx-names"

name=$(fuzzel --dmenu --prompt-only "Context $ctx: " \
	--config "$(dirname "$0")/ctx-name.ini") || exit 0

grep -v "^$ctx " "$file" 2>/dev/null >"$file.tmp"
[ -n "$name" ] && echo "$ctx $name" >>"$file.tmp"
mv "$file.tmp" "$file"

# Tell waybar to redraw
hyprctl eval 'hl.dispatch(hl.dsp.event("ctx>>name"))' >/dev/null

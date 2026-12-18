#!/usr/bin/env bash
# Asks for the name and start directory of context $1. Runs in a floating terminal.
# Empty clears a value. Stored in $XDG_RUNTIME_DIR, so it is gone after logout.

ctx="$1"
names="$XDG_RUNTIME_DIR/hypr-ctx-names"
dirs="$XDG_RUNTIME_DIR/hypr-ctx-dirs"

get() {
	sed -n "s/^$ctx //p" "$1" 2>/dev/null
}

store() {
	grep -v "^$ctx " "$1" 2>/dev/null >"$1.tmp"
	[ -n "$2" ] && printf '%s %s\n' "$ctx" "$2" >>"$1.tmp"
	mv "$1.tmp" "$1"
}

cd "$HOME" || exit 1
echo "Context $ctx  (Tab completes, Ctrl+C cancels)"

read -e -p "Name: " -i "$(get "$names")" name || exit 0

current=$(get "$dirs")
current=${current/#$HOME/\~}
while true; do
	read -e -p "Dir:  " -i "$current" dir || exit 0
	dir=${dir/#\~/$HOME}
	if [ -z "$dir" ]; then
		break
	elif [ -d "$dir" ]; then
		dir=$(realpath -- "$dir")
		break
	fi
	echo "Not a directory"
	current=${dir/#$HOME/\~}
done

store "$names" "$name"
store "$dirs" "$dir"

# Tell waybar to redraw
hyprctl eval 'hl.dispatch(hl.dsp.event("ctx>>name"))' >/dev/null

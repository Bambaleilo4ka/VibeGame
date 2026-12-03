#!/usr/bin/env bash
# Starts Tintling with the local Godot install (override with GODOT=/path/to/godot).
GODOT="${GODOT:-$HOME/Software/Godot/Godot_v4.7.2-stable_mono_linux_x86_64/Godot_v4.7.2-stable_mono_linux.x86_64}"
cd "$(dirname "$0")" || exit 1
# a fresh clone has no .godot/ cache yet: import once so scripts and the logo load
[ -d .godot ] || "$GODOT" --headless --path . --import
exec "$GODOT" --path . "$@"

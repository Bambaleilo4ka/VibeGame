# Tintling (Godot 4 port)

1:1 port of `games/tintling/index.html` (canvas/JS) to Godot 4.7 (GDScript, GL Compatibility renderer).

Run: `./run.sh` (or open `project.godot` in Godot and press F5). F11 toggles fullscreen.
Save data (leaderboard) lives in Godot's `user://tintling.json`.

Files
- `logic.gd`  – level data, physics, player, enemies, the three bosses (pure simulation)
- `art.gd`    – level + parallax art baked once into SubViewport textures
- `render.gd` – world / characters / bosses / HUD / menus drawing
- `cv.gd`     – tiny Canvas2D-compatible layer on RenderingServer (keeps the drawing code a literal port)
- `sfx.gd`    – synthesised sound effects (same tones as the Web Audio version)
- `main.gd`   – input + main loop. Debug flags after `--`: `--play=knight|tint --level=N --x=COL --fuzz --god --shot=out.png --frames=N`

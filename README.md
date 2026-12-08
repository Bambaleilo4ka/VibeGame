# Tintling (Godot 4 port)

1:1 port of `games/tintling/index.html` (canvas/JS) to Godot 4.7 (GDScript, Mobile (Vulkan) renderer with 2D anti-aliasing).

Works fully offline. The window starts maximized; the view widens with the window (from 16:10 up to very wide screens, without side bars).

Combined from two versions: E heals, Q is the character ability, K is the star-powered strong attack.
A new run starts with a prologue of 13 steps that teaches the controls (Enter skips it). `--play=knight --bot` plays it through automatically.

Run: `./run.sh` (or open `project.godot` in Godot and press F5). F11 toggles fullscreen, F2 switches between the new and the old sprites, F3 between the new and the old background.
Health also shows on the hero: the knight's candle burns down, Tintling's ink drains.
The strong attack (K / right click) uses one charge: fire for the candle knight (max 2), an ink stroke for Tintling (max 3; pierces, grows with each foe, slows).
Tintling also attacks faster for less stamina, and finds a third star in each chapter.
Charges come only from blue stars; there are two per chapter, and they return only after you die. `--stars` starts with full charges.
Save data (leaderboard) lives in Godot's `user://tintling.json`.

Files
- `logic.gd`  – level data, physics, player, enemies, the three bosses (pure simulation)
- `art.gd`    – level + parallax art baked once into SubViewport textures
- `sprites.gd` – the detailed sprites (override the originals in render.gd)
- `render.gd` – world / characters / bosses / HUD / menus drawing
- `cv.gd`     – tiny Canvas2D-compatible layer on RenderingServer (keeps the drawing code a literal port)
- `sfx.gd`    – synthesised sound effects (same tones as the Web Audio version)
- Controls: E heals, Q uses the character ability (Kerzenritter: red-hot scythe, +30 % damage for 7 s; Tintling: ink blade, drops slow monsters by 40 %). 15 s cooldown, costs 70 % stamina. Tuning constants (`AB_*`, `HOT_MUL`, `INK_SLOW*`) sit at the top of `logic.gd`.
- `main.gd`   – input + main loop. Debug flags after `--`: `--play=knight|tint --buff --level=N --x=COL --fuzz --god --shot=out.png --frames=N`

Online duel (2 players)
- Title screen → "DUELL-ARENA" (←→ + Enter, or click), name, hero. One player presses `H` (host; the port is opened on the router via UPnP and the public IP is shown), the other `J` and types the host's IP (port 7777 UDP; `Ctrl+V` pastes). If UPnP fails, forward UDP 7777 manually or use a VPN such as Tailscale. Everyone plays the hero they picked; first to 2 rounds wins, the host starts a rematch with Enter.
- `duel.gd` – ENet connection, rounds, hit exchange. Each client simulates only its own fighter; the attacker decides a hit and sends it to the victim. Damage is scaled by `DUEL_DMG`.
- Debug: `./run.sh -- --duel=host` and `./run.sh -- --duel=join --ip=127.0.0.1 --pname=Name --char=0|1` (also `--duelhp=N` to start rounds nearly dead).

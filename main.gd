extends TSprites
## Entry point: input, main loop, debug hooks.

var args := {}
var frame := 0
var acc_u := 0
var acc_r := 0
var hold: Array = []
const KEYMAP := {KEY_SPACE: "Space", KEY_UP: "ArrowUp", KEY_DOWN: "ArrowDown", KEY_LEFT: "ArrowLeft", KEY_RIGHT: "ArrowRight", KEY_SHIFT: "ShiftLeft",
	KEY_TAB: "Tab", KEY_ENTER: "Enter", KEY_KP_ENTER: "Enter", KEY_ESCAPE: "Escape", KEY_BACKSPACE: "Backspace"}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var p = a.trim_prefix("--").split("=", true, 1)
		args[p[0]] = p[1] if p.size() > 1 else "1"
	var t0 = Time.get_ticks_msec()
	dbg = args.get("dbg", "")
	fit_view()
	sfx = Sfx.new()
	add_child(sfx)
	duel = TDuel.new()
	duel.name = "Duel"  # same node path on both machines, so the RPCs find each other
	duel.g = self
	add_child(duel)
	if args.has("fps"): print("sfx ms ", Time.get_ticks_msec() - t0)
	Input.set_default_cursor_shape(Input.CURSOR_CROSS)
	setup_render()
	classic = args.has("classic")
	old_bg = args.has("oldbg")
	if args.has("fps"): print("setup ms ", Time.get_ticks_msec() - t0)
	loadSave()
	for i in range(90):
		ash.append({"x": randf() * VW, "y": randf() * VH, "s": rnd(10, 35), "w": rnd(0, 6), "r": rnd(0.8, 2.2)})
	newRun()
	if args.has("play"):
		playerName = "Test"; charIdx = 1 if args.play == "tint" else 0
		level = int(args.get("level", "0")) - 1
		newRun()
		if args.has("level"):
			loadLevel(int(args.level))
			if args.has("x"): P.x = float(args.x) * T; P.cp = {"x": P.x, "y": P.y}; cam.x = clampf(P.x - VW / 2.0, 0, COLS * T - VW)
		state = "play"; stateT = 0.0
		if args.has("buff"): P.buffT = AB_DUR - 0.5; P.abCd = AB_CD
	if args.has("hold"): hold = args.hold.split(",")
	if args.has("stars"): P.mana = maxCharges()  # debug: start with full charges
	if args.has("chars"): state = "char"; stateT = 1.0  # debug: character select screen
	if args.has("duel"):  # debug: --duel=host|join [--ip=A.B.C.D] [--pname=Name] [--char=0|1]
		playerName = args.get("pname", "Spieler"); charIdx = int(args.get("char", "0"))
		duel.auto(args.duel, args.get("ip", "127.0.0.1"))

# height is always 720 logical pixels; wider windows simply see more of the world (no side bars up to 5:1).
# Checked every frame: a resize signal alone is not reliable on every window system.
func fit_view() -> void:
	var win = get_window()
	if win.size.y <= 0: return
	var w = clampi(ceili(VH * float(win.size.x) / win.size.y), 1152, 3600)
	if w != VW or win.content_scale_size != Vector2i(w, VH):
		VW = w
		win.content_scale_size = Vector2i(w, VH)

# debug: plays the prologue through with ordinary key presses (--play=knight --bot), proves it can be finished
var bot_log := {}
var casts := 0
var last_act = null
func bot() -> void:
	if state != "play": return
	idle = 0.0; mouse.active = false
	if level != TUTORIAL:
		print("BOT finished: chapter I reached at frame ", frame, " time=", snappedf(time, 0.1)); get_tree().quit(); return
	var col = (P.x + P.w / 2) / T
	for k in ["KeyD", "Space"]: keys[k] = false
	var go = true
	var ahead = floori((P.x + P.w + 22) / T)
	var wall = solid(ahead, floori((P.y + P.h - 10) / T)) and not tutBlocked(ahead, 10)
	var gap = rawTile(floori((P.x + P.w + 6) / T), floori((P.y + P.h + 4) / T)) != "#"
	var target = null
	for e in enemies:
		if absf(e.x - P.x) < 110 and (target == null or absf(e.x - P.x) < absf(target.x - P.x)): target = e
	keys["KeyW"] = false
	if target != null:
		var dx = target.x - P.x
		go = false
		P.face = signf(dx) if dx != 0 else 1.0
		if target.t == "f" and absf(dx) < 70: keys["KeyW"] = true
		if frame % 24 == 0: pressed["KeyJ"] = true
	if col > 109 and col < 123 and not tut.heavy:
		go = go and col < 121
		if frame % 60 == 0: pressed["KeyK"] = true
	if tut.hurt and not tut.heal:
		go = false
		if P.ground and P.act == null and frame % 20 == 0: pressed["KeyE"] = true
	if col > 213 and col < 223 and not tut.ability:
		go = false
		if P.act == null and frame % 30 == 0: pressed["KeyQ"] = true
	if P.ground and (wall or gap) and go: pressed["Space"] = true
	if not P.ground and P.vy < 0: keys["Space"] = true
	var dash_zone = (col > 60 and col < 70) or (col > 76 and col < 86) or (col > 166 and col < 176)
	if dash_zone and not P.ground and P.vy > -150 and P.airRoll: pressed["ShiftLeft"] = true
	if go: keys["KeyD"] = true
	var mark = int(col / 10)
	if not bot_log.has(mark):
		bot_log[mark] = true; print("BOT col ", int(col), " frame ", frame, " hp ", P.hp, " gates ", tut)
	if frame % 600 == 0: print("BOT at col ", snappedf(col, 0.1), " frame ", frame)

func code_of(e: InputEventKey) -> String:
	var k = e.physical_keycode
	if KEYMAP.has(k): return KEYMAP[k]
	if k >= KEY_A and k <= KEY_Z: return "Key" + char(k)
	return ""

func _input(event: InputEvent) -> void:
	if args.has("bot"): return  # debug runs: real keys and clicks must not interfere
	if event is InputEventKey:
		if event.pressed and not event.echo and event.physical_keycode == KEY_F3 and state != "name":
			old_bg = not old_bg  # compare the old and the new background
			if P.has("msg"): P.msg = {"t": "Alter Hintergrund" if old_bg else "Neuer Hintergrund", "time": 1.4}
			return
		if event.pressed and not event.echo and event.physical_keycode == KEY_F2 and state != "name":
			classic = not classic  # compare the old and the new sprites
			if P.has("msg"): P.msg = {"t": "Alte Sprites" if classic else "Neue Sprites", "time": 1.4}
			return
		if event.pressed and event.physical_keycode == KEY_F11:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
			return
		idle = 0.0
		if state == "duel_ip":  # typing the host's address
			duel.key_input(event)
			get_viewport().set_input_as_handled()
			return
		if event.pressed and state == "name":
			if event.echo and event.keycode != KEY_BACKSPACE: return
			if event.keycode == KEY_BACKSPACE: nameInput = nameInput.substr(0, nameInput.length() - 1)
			elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
				if nameInput.strip_edges() != "":
					playerName = nameInput.strip_edges(); state = "char"; stateT = 0.0
			elif event.keycode == KEY_ESCAPE: state = "title"; stateT = 0.0
			elif event.unicode > 31 and nameInput.length() < 12:
				var ch = char(event.unicode)
				var re = RegEx.new(); re.compile("^[\\wäöüÄÖÜß .\\-]$")
				if re.search(ch) != null: nameInput += ch
			get_viewport().set_input_as_handled()
			return
		var code = code_of(event)
		if code == "": return
		if event.pressed:
			if not event.echo:
				if not keys.get(code, false): pressed[code] = true
				keys[code] = true
			get_viewport().set_input_as_handled()
		else:
			keys[code] = false
	elif event is InputEventMouseMotion:
		mouse.x = event.position.x; mouse.y = event.position.y; mouse.active = true; mouseT = 0.0; idle = 0.0
	elif event is InputEventMouseButton:
		mouse.x = event.position.x; mouse.y = event.position.y; idle = 0.0; mouseT = 0.0
		if event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT: pressed["Mouse0"] = true
			elif event.button_index == MOUSE_BUTTON_RIGHT: pressed["Mouse2"] = true

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT: keys.clear()

func _process(delta: float) -> void:
	frame += 1
	fit_view()
	if args.has("size"):  # debug: force a window shape (applied late, the compositor ignores it during startup)
		if frame == 20: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		if frame == 60:
			var wh = args.size.split("x")
			DisplayServer.window_set_size(Vector2i(int(wh[0]), int(wh[1])))
	for h in hold: keys[h] = true
	if args.has("fuzz"):
		var pool = ["KeyA", "KeyD", "Space", "ShiftLeft", "KeyQ", "KeyW", "KeyJ", "KeyK", "Mouse0", "Mouse2", "KeyS", "KeyE"]
		if frame % 6 == 0:
			for k in pool: keys[k] = randf() < 0.35
		for k in pool:
			if randf() < 0.06: pressed[k] = true
		mouse.active = true; mouseT = 0.0; mouse.x = rnd(0, VW); mouse.y = rnd(100, 700)
		if state == "dead": P.hp = 0.0
	var t0 = Time.get_ticks_usec()
	if args.has("spam") and frame > int(args.get("from", "0")):
		for k in args.spam.split(","):
			pressed[k] = true; keys[k] = true
		if P.act != null and P.act.t > 1.5 and state == "play": print("STUCK act=", P.act.type, " t=", P.act.t, " st=", P.st)
	if args.has("god") and state == "play" and not P.is_empty(): P.hp = P.maxHp; P.ghost = P.maxHp
	if args.has("hp") and state == "play" and not P.is_empty(): P.hp = float(args.hp); P.ghost = P.hp  # debug: fixed health
	if args.has("bot"): bot()
	update(minf(0.033, delta))
	var t1 = Time.get_ticks_usec()
	if args.has("count"):  # debug: how many strong attacks actually happen
		if P.act != null and not is_same(P.act, last_act) and P.act.type == "atk" and P.act.heavy: casts += 1
		last_act = P.act
		if args.has("quit") and frame == int(args.quit): print("CASTS ", casts, " charges left ", P.mana, " stars lying ", pickups.size(), " char ", CH().id)
	render_frame()
	var t2 = Time.get_ticks_usec()
	acc_u += t1 - t0; acc_r += t2 - t1
	if args.has("fps") and frame % 120 == 0:
		print("draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " objs ", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), " proc ", Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, " fps ", Engine.get_frames_per_second(), " delta ", delta * 1000.0)
		print("avg update us ", acc_u / 120, " render us ", acc_r / 120, " segs ", cvW.used, "/", cvU.used)
		acc_u = 0; acc_r = 0
	pressed.clear()
	var zap_now = args.has("onink") and frame > int(args.get("from", "0")) and strokes.size() > 0 and strokes[0].len > 420.0  # debug: catch an ink stroke
	if args.has("onfire"): zap_now = frame > int(args.get("from", "0")) and blasts.size() >= 3 and blasts[2].delay <= 0 and blasts[0].t < 0.45
	if args.has("onwave"): zap_now = frame > int(args.get("from", "0")) and shots.any(func(s): return s.k == "wave" and s.life < 1.3 and s.life > 1.15)
	if args.has("shot") and (zap_now if (args.has("onink") or args.has("onfire") or args.has("onwave")) else frame == int(args.get("frames", "120"))):
		print("window ", get_window().size, " view width ", VW)
		print("PLAYER screen_x ", P.x - cam.x, " y ", P.y, " hp ", P.hp, " inv ", P.inv, " state ", state, " act ", P.act, " enemies ", enemies.map(func(e): return [e.t, int(e.x - cam.x), int(e.y)]))
		get_viewport().get_texture().get_image().save_png(args.shot)
		get_tree().quit()
	if args.has("fps") and (frame < 6 or frame % 20 == 0) and frame < 200: print("frame ", frame, " t=", Time.get_ticks_msec())
	if args.has("fps") and frame % 120 == 0: print("FPS ", Engine.get_frames_per_second(), " state=", state, " parts=", parts.size(), " shots=", shots.size(), " hp=", P.hp)
	if args.has("quit") and frame == int(args.quit): get_tree().quit()

extends TRender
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
	sfx = Sfx.new()
	add_child(sfx)
	if args.has("fps"): print("sfx ms ", Time.get_ticks_msec() - t0)
	Input.set_default_cursor_shape(Input.CURSOR_CROSS)
	setup_render()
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
	if args.has("hold"): hold = args.hold.split(",")

func code_of(e: InputEventKey) -> String:
	var k = e.physical_keycode
	if KEYMAP.has(k): return KEYMAP[k]
	if k >= KEY_A and k <= KEY_Z: return "Key" + char(k)
	return ""

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.pressed and event.physical_keycode == KEY_F11:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
			return
		idle = 0.0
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
	for h in hold: keys[h] = true
	if args.has("fuzz"):
		var pool = ["KeyA", "KeyD", "Space", "ShiftLeft", "KeyQ", "KeyW", "KeyJ", "KeyK", "Mouse0", "Mouse2", "KeyS"]
		if frame % 6 == 0:
			for k in pool: keys[k] = randf() < 0.35
		for k in pool:
			if randf() < 0.06: pressed[k] = true
		mouse.active = true; mouseT = 0.0; mouse.x = rnd(0, VW); mouse.y = rnd(100, 700)
		if state == "dead": P.hp = 0.0
		if args.has("god") and state == "play": P.hp = P.maxHp; P.ghost = P.maxHp
	var t0 = Time.get_ticks_usec()
	if args.has("spam"):
		pressed[args.spam] = true
		keys[args.spam] = true
		if P.act != null and P.act.t > 1.5 and state == "play": print("STUCK act=", P.act.type, " t=", P.act.t, " st=", P.st)
	update(minf(0.033, delta))
	var t1 = Time.get_ticks_usec()
	render_frame()
	var t2 = Time.get_ticks_usec()
	acc_u += t1 - t0; acc_r += t2 - t1
	if args.has("fps") and frame % 120 == 0:
		print("draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " objs ", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), " proc ", Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, " fps ", Engine.get_frames_per_second(), " delta ", delta * 1000.0)
		print("avg update us ", acc_u / 120, " render us ", acc_r / 120, " segs ", cvW.used, "/", cvU.used)
		acc_u = 0; acc_r = 0
	pressed.clear()
	if args.has("shot") and frame == int(args.get("frames", "120")):
		get_viewport().get_texture().get_image().save_png(args.shot)
		get_tree().quit()
	if args.has("fps") and (frame < 6 or frame % 20 == 0) and frame < 200: print("frame ", frame, " t=", Time.get_ticks_msec())
	if args.has("fps") and frame % 120 == 0: print("FPS ", Engine.get_frames_per_second(), " state=", state, " parts=", parts.size(), " shots=", shots.size(), " hp=", P.hp)
	if args.has("quit") and frame == int(args.quit): get_tree().quit()

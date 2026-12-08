class_name TDuel
extends Node
## Online duel for two players (Godot ENet, UDP port 7777).
## Every client simulates only its own fighter. The other fighter is a "ghost" that mirrors the packets it receives
## and doubles as a target in the enemy pools, so all the existing attacks (swings, fire, ink) work on it unchanged.
## A hit is decided by the attacker and sent to the victim, who applies it to himself (dash frames included).

const PORT := 7777
const WIN_ROUNDS := 2     # first to two rounds wins the duel
const DUEL_DMG := 0.55    # the adventure damage is scaled down: a duel should last longer than three hits
const COUNT_T := 3.0
const END_T := 2.8
const OPP_ID := 9001
const SEND_DT := 1.0 / 60.0

var g  # the game (main.gd); untyped because main.gd adds debug members on top of TSprites
var peer: ENetMultiplayerPeer
var host := false
var connected := false
var arena_loaded := false
var ipInput := "127.0.0.1"
var opp: Dictionary = {}
var oppName := ""
var oppChar := "knight"
var myScore := 0
var oppScore := 0
var roundNo := 1
var msg := ""
var sendT := 0.0
var endText := ""
var auto_role := ""

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_gone)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_gone)

# ---------------- menus ----------------
func open_menu() -> void:
	g.state = "duel_menu"; g.stateT = 0.0; msg = ""

func local_ips() -> Array:
	var out := []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."): out.append(a)
	return out

func start_host() -> void:
	peer = ENetMultiplayerPeer.new()
	if peer.create_server(PORT, 1) != OK:
		peer = null; msg = "Port %d ist belegt." % PORT; return
	multiplayer.multiplayer_peer = peer
	host = true; msg = ""
	g.state = "duel_lobby"; g.stateT = 0.0
	open_port()

# ---------------- internet play: open the UDP port on the home router (UPnP), no relay server needed ----------------
var upnp: UPNP
var upnp_thread: Thread
var upnp_status := ""   # "", "search", "ok", "fail"
var public_ip := ""

func open_port() -> void:
	upnp_status = "search"; public_ip = ""
	upnp_thread = Thread.new()
	upnp_thread.start(_upnp_job)

func _upnp_job() -> void:  # runs in a thread: discovering the router blocks for a couple of seconds
	var u := UPNP.new()
	if u.discover(2000, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() != null and u.get_gateway().is_valid_gateway():
		if u.add_port_mapping(PORT, PORT, "Tintling Duell", "UDP", 0) == UPNP.UPNP_RESULT_SUCCESS:
			upnp = u; public_ip = u.query_external_address(); upnp_status = "ok"; return
	upnp_status = "fail"

func close_port() -> void:
	if upnp_thread != null and upnp_thread.is_started(): upnp_thread.wait_to_finish()
	if upnp != null: upnp.delete_port_mapping(PORT, "UDP")
	upnp = null; upnp_thread = null; upnp_status = ""; public_ip = ""

func _exit_tree() -> void:
	close_port()

func start_join() -> void:
	var addr := ipInput.strip_edges()
	var port := PORT
	if addr.contains(":"):
		var p := addr.split(":")
		addr = p[0]; port = int(p[1])
	peer = ENetMultiplayerPeer.new()
	if addr == "" or peer.create_client(addr, port) != OK:
		peer = null; msg = "Adresse ungültig."; g.state = "duel_ip"; return
	multiplayer.multiplayer_peer = peer
	host = false; msg = ""
	g.state = "duel_lobby"; g.stateT = 0.0

func key_input(e: InputEventKey) -> void:
	if not e.pressed or (e.echo and e.keycode != KEY_BACKSPACE): return
	if e.keycode == KEY_BACKSPACE: ipInput = ipInput.substr(0, ipInput.length() - 1)
	elif e.keycode == KEY_ENTER or e.keycode == KEY_KP_ENTER:
		if ipInput.strip_edges() != "": start_join()
	elif e.keycode == KEY_ESCAPE: g.state = "duel_menu"; g.stateT = 0.0
	elif e.keycode == KEY_V and e.is_command_or_control_pressed():
		for ch in DisplayServer.clipboard_get().strip_edges():
			if ipInput.length() < 40 and ch in "0123456789.:abcdefghijklmnopqrstuvwxyz-": ipInput += ch
	elif e.unicode > 31 and ipInput.length() < 40:
		var ch := char(e.unicode).to_lower()
		if ch in "0123456789.:abcdefghijklmnopqrstuvwxyz-": ipInput += ch

func leave(to := "duel_menu") -> void:
	if peer != null: peer.close()
	peer = null; multiplayer.multiplayer_peer = null
	close_port()
	connected = false; opp = {}; msg = ""
	if arena_loaded:
		arena_loaded = false; g.newRun()
	g.timeScale = 1.0; g.slowT = 0.0
	g.state = to; g.stateT = 0.0

# debug: --duel=host or --duel=join [--ip=...] starts straight into a duel
func auto(role: String, ip: String) -> void:
	auto_role = role; ipInput = ip
	if role == "host": start_host()
	else: start_join()

# ---------------- connection ----------------
func _on_peer_connected(_id: int) -> void:
	connected = true
	r_hello.rpc(g.playerName if g.playerName != "" else "???", g.CH().id)

func _on_peer_gone(_id: int) -> void: _lost()
func _on_server_gone() -> void: _lost()
func _on_connection_failed() -> void:
	leave("duel_menu"); msg = "Keine Verbindung."

func _lost() -> void:
	if not g.state.begins_with("duel"): return
	if g.state in ["duel_menu", "duel_ip"]: return
	if arena_loaded and g.state != "duel_end":
		endText = "Mitspieler hat das Spiel verlassen"
		g.state = "duel_end"; g.stateT = 0.0
	else:
		leave("duel_menu"); msg = "Verbindung getrennt."

@rpc("any_peer", "call_remote", "reliable")
func r_hello(nm: String, ch: String) -> void:
	oppName = nm.substr(0, 12); oppChar = ch if ch in ["knight", "tint"] else "knight"
	if host:
		r_begin.rpc()
		start_match()

@rpc("any_peer", "call_remote", "reliable")
func r_begin() -> void:
	start_match()

# ---------------- match ----------------
func start_match() -> void:
	myScore = 0; oppScore = 0; roundNo = 1; endText = ""
	g.newRun()
	g.loadLevel(g.ARENA)
	arena_loaded = true
	g.P.maxFlasks = 2
	opp = g.P.duplicate(true)
	opp.merge({"id": OPP_ID, "t": "O", "duel": true, "dead": false, "burn": 0.0, "burnT": 0.0, "slow": 0.0, "slowT": 0.0, "char": oppChar}, true)
	new_round()

func new_round() -> void:
	var P = g.P
	P.hp = P.maxHp; P.ghost = P.maxHp; P.ghostT = 0.0; P.st = P.maxSt; P.stDelay = 0.0; P.flasks = 2
	P.act = null; P.vx = 0.0; P.vy = 0.0; P.inv = 0.0; P.buffT = 0.0; P.abCd = 0.0; P.ghosts = []; P.msg = null
	P.mana = g.maxCharges()
	if g.args.has("duelhp"): P.hp = float(g.args.duelhp); P.ghost = P.hp  # debug: start every round nearly dead
	P.x = (5.0 if host else 66.0) * g.T; P.y = 15 * g.T - P.h; P.face = 1.0 if host else -1.0
	P.swAng = 0.0 if host else PI; P.swPrev = P.swAng
	g.inkDrops = []; g.strokes = []; g.blasts = []; g.shots = []; g.parts = []
	g.spawnPickups()
	g.timeScale = 1.0; g.slowT = 0.0; g.flashT = 0.0; g.freeze = 0.0
	g.enemies = [opp]
	g.cam.x = clampf(P.x - g.VW / 2.0, 0, maxf(0.0, g.COLS * g.T - g.VW))
	g.state = "duel_count"; g.stateT = 0.0
	if g.args.has("duel"): print("DUEL round ", roundNo, " score ", myScore, ":", oppScore)

# ---------------- per-frame ----------------
func update(rdt: float, dt: float) -> void:
	var st: String = g.state
	if st == "duel_menu":
		g.cam.x = 300 + sin(g.stateT * 0.08) * 250
		if g.hit(["Escape"]): g.state = "char"; g.stateT = 0.0
		elif g.hit(["KeyH"]): start_host()
		elif g.hit(["KeyJ"]): g.state = "duel_ip"; g.stateT = 0.0; msg = ""
		return
	if st == "duel_ip":
		g.cam.x = 300 + sin(g.stateT * 0.08) * 250
		return
	if st == "duel_lobby":
		g.cam.x = 300 + sin(g.stateT * 0.08) * 250
		if g.hit(["Escape"]): leave("duel_menu")
		elif not host and g.stateT > 8.0 and not connected: leave("duel_menu"); msg = "Keine Verbindung."
		return
	if st == "duel_end":
		if g.hit(["Escape"]): leave("char")
		elif host and connected and g.hit(["Enter", "Space"]):
			r_begin.rpc(); start_match()
		return
	# a running match: duel_count, duel, duel_roundend
	if g.hit(["Escape"]): leave("char"); return
	if g.freeze > 0:
		g.freeze -= rdt; send_state(rdt); return
	g.time += rdt
	age_opponent(dt)
	if st == "duel_count":
		var P = g.P
		P.vx = 0.0; P.vy = 0.0
		if g.stateT >= COUNT_T:
			g.state = "duel"; g.stateT = 0.0; g.sfx.play("bell")
	else:
		g.updatePlayer(dt)
		g.updateInk(dt); g.updateStrokes(dt); g.updateBlasts(dt)
		for b in g.pickups:
			b.ph += dt
			if g.overlap(b, g.P) and g.P.mana < g.maxCharges():
				b.got = true; g.P.mana += 1; g.sfx.play("pick"); g.burst(b.x + 8, b.y + 8, "#9fd0ff", 8, 140, 0.4, {"add": true})
		g.pickups = g.pickups.filter(func(b): return not b.got)
		if st == "duel_roundend" and g.stateT > END_T:
			if myScore >= WIN_ROUNDS or oppScore >= WIN_ROUNDS:
				endText = "SIEG" if myScore > oppScore else ("NIEDERLAGE" if oppScore > myScore else "UNENTSCHIEDEN")
				g.state = "duel_end"; g.stateT = 0.0
				g.sfx.play("win" if myScore > oppScore else "die")
			else:
				roundNo += 1; new_round()
	send_state(rdt)
	# the camera frames both fighters
	if not opp.is_empty():
		var mid: float = (g.P.x + g.P.w / 2 + opp.x + opp.w / 2) / 2.0
		var maxc: float = g.COLS * g.T - g.VW
		if maxc <= 0: g.cam.x = maxc / 2.0
		else: g.cam.x = clampf(g.cam.x + (mid - g.VW / 2.0 - g.cam.x) * minf(1.0, 6 * rdt), 0, maxc)

const ACT_KEYS := ["type", "t", "dur", "heavy", "combo", "aim", "s0", "s1", "reach", "wind", "active", "rec", "d", "down", "done"]

func send_state(rdt: float) -> void:
	sendT += rdt
	if sendT < SEND_DT or not connected: return
	sendT = 0.0
	var P = g.P
	var act = null
	if P.act != null:  # only what the drawing code needs, to keep the packet under one MTU
		act = {}
		for k in ACT_KEYS:
			if P.act.has(k): act[k] = P.act[k]
	r_state.rpc({"x": P.x, "y": P.y, "vx": P.vx, "vy": P.vy, "face": P.face, "ground": P.ground, "hp": P.hp, "maxHp": P.maxHp, "ghost": P.ghost,
		"st": P.st, "maxSt": P.maxSt, "act": act, "inv": P.inv, "run": P.run, "swAng": P.swAng, "swPrev": P.swPrev, "trail": P.trail,
		"buffT": P.buffT, "abCd": P.abCd, "mana": P.mana, "flasks": P.flasks})

@rpc("any_peer", "call_remote", "unreliable_ordered")
func r_state(s: Dictionary) -> void:
	if opp.is_empty(): return
	for k in s: opp[k] = s[k]
	if opp.act != null:
		opp.act["hitSet"] = {}
		if opp.act.type == "dash": opp.ghosts.append({"x": opp.x, "y": opp.y, "f": opp.face, "l": 0.22})  # dash afterimages, rebuilt locally

# the ghosts of the other duellist fade out here (for my own fighter updatePlayer does this)
func age_opponent(dt: float) -> void:
	if opp.is_empty(): return
	for gh in opp.ghosts: gh.l -= dt
	opp.ghosts = opp.ghosts.filter(func(gh): return gh.l > 0)

# ---------------- combat ----------------
# called from hitEnemy(): my attack touched the other duellist
func hit_opponent(dmg, _poise, dir) -> void:
	if g.state != "duel" or opp.is_empty(): return
	var cx: float = opp.x + opp.w / 2; var cy: float = opp.y + opp.h / 2
	g.burst(cx, cy, "#7a1410", 12, 320, 0.5, {"ang": 0.0 if dir > 0 else PI, "spread": 0.9, "g": 700.0})
	g.burst(cx, cy, "#ffe2b0", 6, 380, 0.25, {"add": true, "r": 2.0})
	g.sfx.play("hit"); g.freeze = maxf(g.freeze, 0.05); g.shake = maxf(g.shake, 5)
	if g.args.has("duel"): print("DUEL hit sent ", maxi(1, roundi(dmg * DUEL_DMG)))
	r_hit.rpc(maxi(1, roundi(dmg * DUEL_DMG)), g.P.x + g.P.w / 2)

@rpc("any_peer", "call_remote", "reliable")
func r_hit(dmg: int, from_x: float) -> void:
	if g.state != "duel": return
	var took: bool = g.damagePlayer(dmg, from_x)
	if g.args.has("duel"): print("DUEL hit received ", dmg, " applied=", took, " hp=", g.P.hp)

# called from die(): my health is gone
func local_died() -> void:
	if g.state != "duel": return
	oppScore += 1
	end_round(false)
	r_died.rpc()

@rpc("any_peer", "call_remote", "reliable")
func r_died() -> void:
	myScore += 1
	if g.state == "duel": end_round(true)

func end_round(won: bool) -> void:
	g.state = "duel_roundend"; g.stateT = 0.0
	g.slowT = 1.0; g.timeScale = 0.35; g.shake = maxf(g.shake, 14)
	g.sfx.play("bell" if won else "die")
	if g.args.has("duel"): print("DUEL round ", roundNo, " over, score ", myScore, ":", oppScore)

# visual copies of the other player's strong attack (they never hurt anyone: the hit table already lists the ghost)
func send_cast(kind: String, pts: Array, side: float) -> void:
	if connected: r_cast.rpc(kind, pts, side)

@rpc("any_peer", "call_remote", "reliable")
func r_cast(kind: String, pts: Array, side: float) -> void:
	if opp.is_empty() or not (g.state == "duel" or g.state == "duel_roundend"): return
	var seen := {OPP_ID: true}
	if kind == "fire":
		for i in range(pts.size()):
			g.blasts.append({"p": pts[i], "delay": i * 0.08, "t": 0.6, "r": 72.0, "hit": seen, "done": false, "dmg": 0, "side": side})
		g.flashT = maxf(g.flashT, 0.18); g.shake = maxf(g.shake, 8); g.sfx.play("fire")
	else:
		g.strokes.append({"o": pts[0], "dir": pts[1], "len": 0.0, "max": 640.0, "t": 0.75, "hit": seen, "count": 0, "seed": randi() % 997,
			"dmg": 0.0, "side": side, "done": false})
		g.sfx.play("ink")

# ---------------- drawing ----------------
func draw_opponent() -> void:
	if opp.is_empty(): return
	g.ctx.tint = Color.WHITE
	if opp.char == "tint": g.drawTintling(opp, g.cam.x, g.stateT)
	else: g.drawKnight(opp, g.cam.x, g.stateT)
	g.txt(oppName, opp.x + opp.w / 2 - g.cam.x, opp.y - 18, 16, "#d8ccb0", "center", 1)

func add_lights() -> void:
	if not opp.is_empty(): g.addlight(opp.x + opp.w / 2 - g.cam.x, opp.y + 10, 400.0, 0.95, null)

func draw_ui() -> void:
	var c = g.ctx
	var VW: float = g.VW
	var st: String = g.state
	var cx := VW / 2.0
	if st == "duel_menu" or st == "duel_ip" or st == "duel_lobby":
		c.fillStyle = g.rgba(0, 0, 0, 0.62); c.fillRect(0, 0, VW, g.VH)
		g.txt("DUELL", cx, 130, 84, "#efe3c4", "center", 14, Color("#e6c47a"))
		g.txt("Zwei Spieler, zwei Rechner, ein Sieger  ·  bis %d Siege" % WIN_ROUNDS, cx, 190, 22, "#b8a47a", "center", 2)
		if st == "duel_menu":
			g.txt("H   Spiel erstellen (Host)", cx, 320, 34, "#efe3c4", "center", 2)
			g.txt("J   Spiel beitreten", cx, 380, 34, "#efe3c4", "center", 2)
			g.txt("Dein Held: " + g.CH().name, cx, 470, 22, "#e6c47a", "center", 2)
			g.txt("ESC  zurück", cx, 540, 20, "#8a8070", "center", 2)
		elif st == "duel_ip":
			g.txt("IP-Adresse des Hosts", cx, 300, 30, "#efe3c4", "center", 2)
			var w := 560.0; var x := (VW - w) / 2.0
			g.parchment(x, 330, w, 80, 23)
			var caret := "|" if (Time.get_ticks_msec() / 500) % 2 == 1 else " "
			g.inkTxt(ipInput + caret, cx, 382, 34, g.INK, "center", 2)
			g.txt("ENTER  verbinden        ESC  zurück        STRG+V  einfügen", cx, 470, 20, "#b8a47a", "center", 2)
			g.txt("Port %d (UDP); mit \"IP:Port\" ein anderer Port" % PORT, cx, 510, 16, "#8a8070")
		else:
			if host:
				g.txt("Warte auf Mitspieler …", cx, 320, 34, "#efe3c4", "center", 2)
				var ips := local_ips()
				g.txt("Im selben Netzwerk:  " + (", ".join(ips) if not ips.is_empty() else "(keine Adresse gefunden)"), cx, 390, 22, "#e6c47a", "center", 2)
				if upnp_status == "search":
					g.txt("Suche Router für das Internet-Spiel …", cx, 440, 20, "#b8a47a", "center", 1)
				elif upnp_status == "ok":
					g.txt("Über das Internet:  " + (public_ip if public_ip != "" else "(IP unbekannt)"), cx, 440, 26, "#e6c47a", "center", 2)
					g.txt("Port %d wurde am Router automatisch geöffnet" % PORT, cx, 475, 16, "#8a8070")
				elif upnp_status == "fail":
					g.txt("Router öffnet den Port nicht automatisch.", cx, 440, 20, "#ff9a6a", "center", 1)
					g.txt("Internet-Spiel: UDP-Port %d am Router freigeben oder ein VPN (z. B. Tailscale) nutzen" % PORT, cx, 475, 16, "#8a8070")
			else:
				g.txt("Verbinde mit %s …" % ipInput, cx, 340, 34, "#efe3c4", "center", 2)
			g.txt("ESC  abbrechen", cx, 540, 20, "#8a8070", "center", 2)
		if msg != "": g.txt(msg, cx, 600, 24, "#ff9a6a", "center", 2)
		return
	g.playerMsg(); g.hud()
	# header: opponent bar and score
	var w2 := 420.0; var x2 := cx - w2 / 2.0; var y2 := 20.0
	var k: float = clampf(opp.hp / opp.maxHp, 0, 1)
	c.fillStyle = g.rgba(0, 0, 0, 0.55); c.fillRect(x2 - 4, y2 - 4, w2 + 8, 26)
	c.fillStyle = g.rgba(150, 150, 200, 0.35); c.fillRect(x2, y2, w2 * clampf(opp.ghost / opp.maxHp, 0, 1), 18)
	c.fillStyle = "#b3261e"; c.fillRect(x2, y2, w2 * k, 18)
	g.txt(oppName, cx, y2 + 46, 20, "#efe3c4", "center", 1)
	g.txt("%d : %d" % [myScore, oppScore], cx, y2 + 84, 32, "#e6c47a", "center", 4)
	g.txt("Runde %d" % roundNo, cx, y2 + 112, 16, "#8a8070", "center", 2)
	if st == "duel_count":
		var n := ceili(COUNT_T - g.stateT)
		g.drawBanner(str(maxi(n, 1)), "#e6c47a", 1.0, 120)
	elif st == "duel" and g.stateT < 0.9:
		g.drawBanner("KAMPF!", "#e8dcc0", clampf((0.9 - g.stateT) * 2.0, 0, 1), 96)
	elif st == "duel_roundend":
		var won: bool = g.P.hp > 0
		g.drawBanner("RUNDE GEWONNEN" if won else "RUNDE VERLOREN", "#e6c47a" if won else "#a3201c", clampf(g.stateT * 2.0, 0, 1), 72)
	elif st == "duel_end":
		c.fillStyle = g.rgba(0, 0, 0, minf(0.7, g.stateT * 0.6)); c.fillRect(0, 0, VW, g.VH)
		var col := "#e6c47a" if endText == "SIEG" else "#a3201c"
		g.txt(endText, cx, 250, 100, col, "center", 12, Color(col))
		g.txt("%s  %d : %d  %s" % [g.playerName, myScore, oppScore, oppName], cx, 330, 32, "#efe3c4", "center", 3)
		if g.stateT > 1.0:
			g.txt("ENTER  Revanche (nur der Host)" if host else "Warte auf den Host für eine Revanche", cx, 520, 24, "#b8a47a", "center", 2)
			g.txt("ESC  zurück", cx, 560, 20, "#8a8070", "center", 2)

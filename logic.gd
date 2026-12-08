class_name TLogic
extends Node2D
## Game state + simulation (1:1 port of the JS version).

var VW := 1280  # logical width, follows the window shape (see fit_view in main.gd)
const VH := 720
const T := 40.0
const ROWS := 18
const BW := 2400
const ROMAN := ["I", "II", "III"]
const TUTORIAL := 3  # index of the prologue in LEVELS (chapters stay 0..2)
# barriers of the prologue: each opens once the player has done the matching action
const TUT_GATES := [{"col": 106, "key": "dummy"}, {"col": 124, "key": "heavy"}, {"col": 146, "key": "archer"}, {"col": 158, "key": "heal"}, {"col": 206, "key": "flyer"}, {"col": 224, "key": "ability"}]
# one short parchment sign per station; "from" is the column where the station starts
const TUT_STEPS := [
	{"from": 0, "title": "Laufen", "keys": ["A", "D"], "hint": "nach rechts", "gate": ""},
	{"from": 14, "title": "Springen", "keys": ["LEERTASTE"], "hint": "halten = höher", "gate": ""},
	{"from": 31, "title": "Stacheln", "keys": ["LEERTASTE"], "hint": "spring hinüber", "gate": ""},
	{"from": 53, "title": "Dash", "keys": ["SHIFT"], "hint": "im Sprung", "gate": ""},
	{"from": 88, "title": "Angriff", "keys": ["J", "oder", "Klick"], "hint": "besiege den Wächter", "gate": "dummy"},
	{"from": 108, "title": "Spezialschlag", "keys": ["K", "oder", "Rechtsklick"], "hint": "erst den Stern holen", "gate": "heavy"},
	{"from": 126, "title": "Der Schütze", "keys": ["J"], "hint": "Pfeile abwehren", "gate": "archer"},
	{"from": 148, "title": "Heilen", "keys": ["E"], "hint": "stillstehen", "gate": "heal"},
	{"from": 160, "title": "Abwärtsschlag", "keys": ["S", "+", "J"], "hint": "in der Luft", "gate": ""},
	{"from": 180, "title": "Rasten", "keys": ["W"], "hint": "an der Laterne", "gate": ""},
	{"from": 192, "title": "Nach oben", "keys": ["W", "+", "J"], "hint": "hol ihn herunter", "gate": "flyer"},
	{"from": 210, "title": "Fähigkeit", "keys": ["Q"], "hint": "braucht Ausdauer", "gate": "ability"},
	{"from": 228, "title": "Bereit", "keys": ["→"], "hint": "durch das Tor", "gate": ""},
]
var tut := {"ability": false, "dummy": false, "heavy": false, "archer": false, "heal": false, "flyer": false, "hurt": false}
const CHARS := [
	{"id": "knight", "name": "Der Kerzenritter", "weapon": "Sense", "desc": ["Ein Ritter aus Wachs.", "Große Reichweite. 2× Feuerschlag."], "speed": 300.0, "reach": [130.0, 155.0], "dmgMul": 1.15, "dashDur": 0.19, "charges": 2, "element": "fire", "atkTime": 1.0, "stLight": 15, "stHeavy": 32, "ability": "Glühende Sense", "abDesc": "+30 % Schaden für 7 s", "stats": [["Tempo", 2], ["Reichweite", 3], ["Kraft", 3]]},
	{"id": "tint", "name": "Tintling", "weapon": "Federklinge", "desc": ["Ein Wesen aus Tinte.", "Schnelle Hiebe. 3× Tintenstrich."], "speed": 345.0, "reach": [115.0, 140.0], "dmgMul": 0.95, "dashDur": 0.22, "charges": 3, "element": "ink", "atkTime": 0.7, "stLight": 9, "stHeavy": 22, "ability": "Tintenklinge", "abDesc": "Tropfen verlangsamen Feinde um 40 %", "stats": [["Tempo", 3], ["Reichweite", 2], ["Kraft", 2]]},
]
const SPEC := {"h": {"w": 30, "h": 46, "hp": 55, "poise": 24}, "a": {"w": 28, "h": 44, "hp": 36, "poise": 14}, "f": {"w": 36, "h": 28, "hp": 26, "poise": 8}}
const BOSSDEF := {
	"morgrim": {"name": "Morgrim, der Glockenwächter", "title": "MORGRIM", "hp": 650, "w": 88, "h": 124, "stag": ["walk", "sweepR", "slamR", "chargeW"]},
	"book": {"name": "Codex Umbra, das verbotene Buch", "title": "CODEX UMBRA", "hp": 760, "w": 120, "h": 76, "stag": ["hover", "recover", "recoverAir"]},
	"statue": {"name": "Aurelia, die steinerne Wächterin", "title": "AURELIA", "hp": 1050, "w": 96, "h": 150, "stag": ["idle", "recover"]},
}
const K := {"jump": ["Space"], "light": ["KeyJ", "KeyX", "Mouse0"], "heavy": ["KeyK", "KeyV", "Mouse2"], "roll": ["ShiftLeft", "ShiftRight", "KeyC", "KeyL"],
	"heal": ["KeyE"], "ability": ["KeyQ"], "up": ["ArrowUp", "KeyW"], "down": ["ArrowDown", "KeyS"], "left": ["ArrowLeft", "KeyA"], "right": ["ArrowRight", "KeyD"]}
const AB_CD := 15.0        # ability cooldown (s), counted from activation
const AB_DUR := 7.0        # buff duration (s)
const AB_COST := 0.7       # fraction of max stamina consumed
const CHARGE_DUR := 1.5    # knight: time holding the scythe in the flame
const HOT_MUL := 1.3       # knight: damage multiplier while red-hot
const INK_SLOW := 0.6      # tintling: inked monsters run at 60 % speed (40 % slower)
const INK_SLOW_T := 3.0    # seconds an ink hit keeps a monster slowed (bosses: 2 s)
var LEVELS := [
	{"name": "Die Krypta", "theme": "krypta", "boss": "morgrim", "cols": 132},
	{"name": "Die Bibliothek", "theme": "biblio", "boss": "book", "cols": 172},
	{"name": "Der Glockenturm", "theme": "glocke", "boss": "statue", "cols": 112},
	{"name": "Die Lehrstunde", "theme": "krypta", "boss": "morgrim", "cols": 248},
	{"name": "Die Arena", "theme": "krypta", "boss": "morgrim", "cols": 72},
]
const ARENA := 4  # index of the duel arena in LEVELS
var duel: Node  # multiplayer duel controller (duel.gd), set up in main.gd
var duel_mode := false  # chosen on the title screen: the hero select leads to the duel lobby instead of the adventure
var titleSel := 0       # highlighted title button: 0 = level mode, 1 = duel arena
func titleBtn(i: int) -> Dictionary:
	return {"x": VW / 2.0 - 360.0 + i * 380.0, "y": 614.0, "w": 340.0, "h": 56.0}

var sfx: Sfx
var COLS := 92
var GATE_COL := 99999
var BOSS_TX := 0
var map: Array = []
var ENTS: Array = []
var level := 0
var gateClosed := false
var charIdx := 0

var keys := {}
var pressed := {}
var mouse := {"x": VW / 2.0, "y": VH / 2.0, "active": false}

var state := "title"
var stateT := 0.0
var idle := 0.0
var P: Dictionary = {}
var enemies: Array = []
var boss: Dictionary = {}
var shots: Array = []
var pickups: Array = []
var shrines: Array = []
var torches: Array = []
var exitDoor: Dictionary = {}
var parts: Array = []
var inkDrops: Array = []
var cam := {"x": 0.0}
var freeze := 0.0
var shake := 0.0
var time := 0.0
var flashT := 0.0
var strokes: Array = []  # Tintling's ink strokes
const STROKE_WIDTH := 70.0
var blasts: Array = []  # fire bursts of the candle knight
var bossDead := false
var bannerText := ""
var bannerT := 0.0
var bannerCol := "#e6c47a"
var timeScale := 1.0
var slowT := 0.0
var deaths := 0
var best := 0.0
var playerName := ""
var nameInput := ""
var resetArm := 0.0
var lastRank := -1
var board: Array = []
var ash: Array = []
var uid := 1
var mouseT := 0.0

# ---------------- helpers ----------------
func rnd(a: float, b: float) -> float: return randf_range(a, b)
func sg(x) -> float: return signf(x)
func sgo(x, d):
	var s = signf(x)
	return s if s != 0.0 else d
func rgba(r, g, b, a := 1.0) -> Color: return Color(r / 255.0, g / 255.0, b / 255.0, a)
func hsh(x, y) -> float:
	var s = x * 374761393.0 + y * 668265263.0
	var h = int(s) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return float(h) / 4294967296.0
func CH() -> Dictionary: return CHARS[charIdx]
func held(l) -> bool:
	for k in l:
		if keys.get(k, false): return true
	return false
func hit(l) -> bool:
	for k in l:
		if pressed.get(k, false): return true
	return false
func angLerp(a, b, t):
	var d = fposmod(fposmod(b - a, TAU) + PI * 3.0, TAU) - PI
	return a + d * t
func prerender_level(_th) -> void: pass

# ---------------- level ----------------
func fill(x0, y0, x1, y1, c := "#") -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			map[y][x] = c
func put(t, x, y) -> void: ENTS.append({"t": t, "x": x, "y": y})
func bits(x0, x1, y) -> void:
	for x in range(x0, x1 + 1): put("o", x, y)

func buildLevel(i: int) -> void:
	var L = LEVELS[i]
	COLS = L.cols
	map = []
	for y in range(ROWS):
		var row = []
		row.resize(COLS)
		row.fill(" ")
		map.append(row)
	ENTS = []
	fill(0, 0, COLS - 1, 1); fill(0, 0, 0, ROWS - 1); fill(COLS - 1, 0, COLS - 1, ROWS - 1)
	match i:
		0:
			fill(0, 15, 33, 17); put("P", 9, 14); put("S", 6, 14); put("t", 2, 10); put("t", 22, 9)
			fill(13, 12, 18, 12); put("h", 27, 14)
			fill(34, 17, 37, 17); fill(34, 16, 37, 16, "^")
			fill(38, 15, 70, 17); fill(42, 13, 43, 14); fill(44, 11, 49, 14); put("a", 47, 10)
			fill(53, 10, 56, 10); bits(54, 54, 9); put("h", 58, 14); put("h", 64, 14); put("f", 60, 7); put("t", 41, 9); put("t", 62, 9)
			put("S", 68, 14)
			fill(71, 17, 82, 17); fill(71, 16, 82, 16, "^"); fill(73, 12, 75, 12); fill(78, 11, 80, 11); put("f", 77, 6)
			fill(83, 15, COLS - 1, 17); put("S", 87, 14); bits(89, 89, 14); put("t", 85, 9)
			put("o3", 30, 14)
			put("G", 92, 14); put("B", 113, 14); put("X", 126, 14); put("t", 98, 8); put("t", 111, 7); put("t", 123, 8)
		1:
			fill(0, 15, 24, 17); put("P", 3, 14); put("S", 6, 14); put("t", 4, 10); put("t", 18, 9)
			fill(10, 12, 14, 12); fill(17, 10, 20, 10); put("h", 21, 14)
			fill(25, 17, 29, 17); fill(25, 16, 29, 16, "^"); fill(26, 12, 28, 12)
			fill(30, 15, 60, 17); fill(34, 12, 40, 12); put("a", 37, 11)
			fill(44, 9, 50, 9); put("a", 47, 8); bits(45, 45, 8)
			put("h", 42, 14); put("h", 54, 14); put("f", 51, 5); put("t", 32, 9); put("t", 57, 9)
			fill(61, 14, 63, 17); fill(64, 13, 66, 17); fill(67, 12, 90, 17); put("S", 72, 11); put("t", 70, 7); put("h", 82, 11); put("t", 86, 7)
			fill(91, 17, 108, 17); fill(91, 16, 108, 16, "^"); fill(93, 11, 95, 11); fill(98, 9, 100, 9); fill(103, 11, 105, 11)
			put("f", 99, 5); put("f", 104, 6)
			fill(109, 15, COLS - 1, 17); put("h", 112, 14); put("a", 117, 14); put("S", 121, 14); bits(123, 123, 14); put("t", 111, 9); put("t", 119, 9)
			put("o3", 33, 14)
			put("G", 125, 14); put("B", 146, 7); put("X", 166, 14); put("t", 131, 8); put("t", 146, 6); put("t", 160, 8)
		2:
			fill(0, 15, 20, 17); put("P", 2, 14); put("S", 4, 14); put("t", 6, 9)
			fill(9, 13, 11, 13); fill(13, 11, 15, 11); fill(17, 9, 20, 17); put("h", 19, 8); put("t", 12, 7)
			fill(21, 15, 54, 17); fill(29, 2, 48, 5); fill(32, 12, 35, 12); bits(33, 33, 11)
			put("h", 27, 14); put("a", 40, 14); put("h", 46, 14); put("f", 37, 8); put("t", 25, 9); put("t", 43, 9)
			fill(55, 17, 58, 17); fill(55, 16, 58, 16, "^")
			fill(59, 15, COLS - 1, 17); put("S", 65, 14); bits(72, 72, 14); put("t", 62, 10); put("t", 70, 10)
			put("o3", 10, 12)
			put("G", 75, 14); put("B", 96, 14); put("X", 106, 14); put("t", 80, 8); put("t", 94, 7); put("t", 104, 8)
	if i == TUTORIAL:
		fill(0, 15, 37, 17); put("P", 3, 14)
		fill(20, 13, 23, 14); fill(26, 11, 28, 14);          # two steps up
		fill(38, 17, 40, 17); fill(38, 16, 40, 16, "^"); fill(41, 15, 45, 17)  # two small pits
		fill(46, 17, 48, 17); fill(46, 16, 48, 16, "^"); fill(49, 15, 61, 17)
		fill(62, 17, 69, 17); fill(62, 16, 69, 16, "^"); fill(70, 15, 77, 17)  # two dash pits
		fill(78, 17, 85, 17); fill(78, 16, 85, 16, "^")
		fill(86, 15, 167, 17)
		put("h", 100, 14); put("h", 118, 14); put("a", 140, 14)
		fill(168, 17, 175, 17); fill(168, 16, 175, 16, "^")                  # down-strike pit
		fill(176, 15, COLS - 1, 17); put("S", 186, 14); put("f", 199, 10)
		put("X", 238, 14); bits(112, 112, 14)
		for tx in [10, 34, 52, 74, 96, 112, 132, 152, 164, 184, 196, 214, 228, 243]: put("t", tx, 9)
	if i == ARENA:
		fill(0, 15, COLS - 1, 17); put("P", 5, 14)
		fill(12, 12, 17, 12); fill(54, 12, 59, 12); fill(32, 9, 39, 9)  # three platforms
		put("o", 14, 11); put("o", 56, 11); put("o3", 35, 8)             # stars for the strong attack
		for tx in [6, 20, 36, 52, 66]: put("t", tx, 9)
	GATE_COL = 99999; BOSS_TX = 0
	for e in ENTS:
		if e.t == "G": GATE_COL = e.x; break
	for e in ENTS:
		if e.t == "B": BOSS_TX = e.x; break

func rawTile(x, y) -> String:
	x = int(x); y = int(y)
	if x < 0 or x >= COLS or y < 0: return "#"
	if y >= ROWS: return "#"
	return map[y][x]
func tile(x, y) -> String:
	x = int(x); y = int(y)
	if x < 0 or x >= COLS or y < 0: return "#"
	if y >= ROWS: return " "
	return map[y][x]
func tutBlocked(x, y) -> bool:
	if level != TUTORIAL or y < 2 or y > 14: return false
	for g in TUT_GATES:
		if int(x) == g.col and not tut[g.key]: return true
	return false
func solid(x, y) -> bool:
	if tutBlocked(x, y): return true
	return tile(x, y) == "#" or (gateClosed and int(x) == GATE_COL and y >= 2 and y <= 14)

# ---------------- entities ----------------
func makeEnemy(t, tx, ty) -> Dictionary:
	var s = SPEC[t]
	var x = tx * T + (T - s.w) / 2.0
	var y = ty * T if t == "f" else (ty + 1) * T - s.h
	uid += 1
	return {"id": uid, "t": t, "x": x, "y": y, "w": float(s.w), "h": float(s.h), "hp": float(s.hp), "maxHp": float(s.hp), "ghost": float(s.hp), "poise": float(s.poise), "maxPoise": float(s.poise),
		"vx": 0.0, "vy": 0.0, "dir": -1.0, "st": "idle", "stT": rnd(0, 1), "flash": 0.0, "barT": 0.0, "hx": x, "hy": y, "ph": rnd(0, 6), "cd": rnd(0.4, 1.2), "arm": 0.9,
		"dmgNum": [], "hitWall": 0.0, "hitDone": false, "dead": false, "ground": false, "home_col": tx, "burn": 0.0, "burnT": 0.0, "slow": 0.0, "slowT": 0.0}
func makeBoss() -> Dictionary:
	var kind = LEVELS[level].boss
	var D = BOSSDEF[kind]
	return {"id": 0, "t": "B", "kind": kind, "x": BOSS_TX * T, "y": 7 * T if kind == "book" else 15 * T - D.h, "w": float(D.w), "h": float(D.h), "hp": float(D.hp), "maxHp": float(D.hp), "ghost": float(D.hp),
		"poise": 160.0, "maxPoise": 160.0, "vx": 0.0, "vy": 0.0, "dir": -1.0, "st": "dormant", "stT": 0.0, "flash": 0.0, "ph": 0.0, "phase": 1, "club": -0.3, "arm": 0.3, "hitDone": false, "combo": 0,
		"cnt": 0, "side": 1, "ground": true, "waveT": -1.0, "dmgNum": [], "hitWall": 0.0, "dead": false, "ghostly": false, "last": "", "last2": "", "after": "", "dest": 0.0, "high": false, "burn": 0.0, "burnT": 0.0, "slow": 0.0, "slowT": 0.0}
func spawnEnemies() -> void:
	enemies = []
	for e in ENTS:
		if e.t in ["h", "a", "f"]: enemies.append(makeEnemy(e.t, e.x, e.y))

func newRun() -> void:
	P = {"x": 0.0, "y": 0.0, "w": 24.0, "h": 38.0, "vx": 0.0, "vy": 0.0, "face": 1.0, "ground": false, "coyote": 0.0, "jbuf": 0.0, "hp": 100.0, "maxHp": 100.0, "ghost": 100.0, "ghostT": 0.0,
		"st": 100.0, "maxSt": 100.0, "stDelay": 0.0, "flasks": 3, "maxFlasks": 3, "mana": 0, "manaFlash": 0.0, "act": null, "inv": 0.0, "airRoll": true, "cp": {"x": 0.0, "y": 0.0}, "safe": {"x": 0.0, "y": 0.0},
		"run": 0.0, "swAng": 0.9, "swPrev": 0.9, "trail": 0, "ghosts": [], "abuf": 0.0, "abufHeavy": false, "abufMouse": false, "dbuf": 0.0, "dashCd": 0.0, "char": CH().id, "msg": null, "hitWall": 0.0,
		"buffT": 0.0, "abCd": 0.0, "stBlink": 0.0, "abDeny": 0.0}
	parts = []; cam = {"x": 0.0}; time = 0.0; deaths = 0; timeScale = 1.0; slowT = 0.0; bannerT = 0.0
	loadLevel(TUTORIAL)

func chapterName(i: int) -> String:
	if i == ARENA: return "DUELL"
	return "PROLOG" if i == TUTORIAL else "KAPITEL " + ROMAN[i]
func startChapterOne() -> void:
	loadLevel(0); time = 0.0; deaths = 0; P.mana = 0; state = "play"; stateT = 0.0
func guardAlive(home: int) -> bool:
	for e in enemies:
		if e.home_col == home and not e.dead: return true
	return false
func openGate(key: String) -> void:
	tut[key] = true; sfx.play("pick")
func updateTutorial() -> void:
	var col = P.x / T
	if not tut.dummy and not guardAlive(100): openGate("dummy")
	if not tut.heavy and col > 107 and P.mana == 0 and P.act == null and pickups.is_empty(): spawnPickups()  # wasted it? the star returns
	if not tut.heavy and col > 107 and col < 125 and P.act != null and P.act.type == "atk" and P.act.heavy: openGate("heavy")
	if not tut.archer and not guardAlive(140): openGate("archer")
	if not tut.hurt and col > 149:
		tut.hurt = true; P.hp = 45.0; P.flasks = P.maxFlasks  # something to heal
	if tut.hurt and not tut.heal:
		if P.flasks == 0 and P.act == null: P.flasks = P.maxFlasks
		if P.act != null and P.act.type == "heal" and P.act.done: openGate("heal")
	if not tut.flyer and not guardAlive(199): openGate("flyer")
	if not tut.ability and col > 208:
		if P.buffT > 0: openGate("ability")
		elif P.act == null or P.act.type != "charge": P.abCd = 0.0  # never stuck waiting for the cooldown

func loadLevel(i: int) -> void:
	level = i; buildLevel(i); prerender_level(i)
	shrines = []; torches = []; pickups = []; shots = []; strokes = []; blasts = []
	var start = {"x": 3 * T, "y": 15 * T - P.h}
	for e in ENTS:
		match e.t:
			"S": shrines.append({"x": e.x * T + T / 2, "y": (e.y + 1) * T, "lit": false})
			"t": torches.append({"x": e.x * T + T / 2, "y": e.y * T + 20, "ph": rnd(0, 6)})
			"X": exitDoor = {"x": e.x * T - 10, "y": (e.y + 1) * T - 150, "w": 80.0, "h": 150.0}
			"P": start = {"x": e.x * T + 8, "y": (e.y + 1) * T - P.h}
	P.x = start.x; P.y = start.y; P.vx = 0.0; P.vy = 0.0; P.act = null; P.cp = start.duplicate(); P.safe = start.duplicate()
	P.hp = P.maxHp; P.ghost = P.maxHp; P.st = P.maxSt; P.flasks = P.maxFlasks
	P.buffT = 0.0; P.abCd = 0.0; inkDrops = []
	spawnPickups(); spawnEnemies(); bossDead = BOSS_TX == 0; boss = makeBoss(); gateClosed = false
	cam.x = clampf(P.x - VW / 2.0, 0, COLS * T - VW)
	tut = {"ability": false, "dummy": false, "heavy": false, "archer": false, "heal": false, "flyer": false, "hurt": false}
	banner("%s · %s" % [chapterName(i), LEVELS[i].name.to_upper()])

# ---------------- physics ----------------
func mv(b, dt) -> void:
	b.hitWall = 0.0; b.x += b.vx * dt
	if b.vx != 0.0:
		var tx = floori((b.x + b.w - 0.01 if b.vx > 0 else b.x) / T)
		for ty in range(floori(b.y / T), floori((b.y + b.h - 0.01) / T) + 1):
			if solid(tx, ty):
				b.x = tx * T - b.w if b.vx > 0 else (tx + 1) * T
				b.hitWall = signf(b.vx)
				break
	b.ground = false; b.y += b.vy * dt
	if b.vy != 0.0:
		var ty2 = floori((b.y + b.h - 0.01 if b.vy > 0 else b.y) / T)
		for tx2 in range(floori(b.x / T), floori((b.x + b.w - 0.01) / T) + 1):
			if solid(tx2, ty2):
				if b.vy > 0:
					b.y = ty2 * T - b.h; b.ground = true
				else:
					b.y = (ty2 + 1) * T
				b.vy = 0.0
				break
func overlap(a, b) -> bool:
	return a.x < b.x + b.w and a.x + a.w > b.x and a.y < b.y + b.h and a.y + a.h > b.y
func spikeHit(r) -> bool:
	for ty in range(floori(r.y / T), floori((r.y + r.h) / T) + 1):
		for tx in range(floori(r.x / T), floori((r.x + r.w) / T) + 1):
			if tile(tx, ty) == "^" and overlap(r, {"x": tx * T + 3, "y": ty * T + T * 0.4, "w": T - 6, "h": T * 0.6}): return true
	return false
func edgeAhead(e) -> bool:
	return not solid(floori((e.x + e.w + 3 if e.dir > 0 else e.x - 3) / T), floori((e.y + e.h + 4) / T))
func burst(x, y, c, n, sp := 260.0, life := 0.5, o := {}) -> void:
	for i in range(n):
		var a = o.ang + rnd(-o.spread, o.spread) if o.has("ang") else rnd(0, TAU)
		var s = sp * rnd(0.3, 1.0)
		parts.append({"x": x, "y": y, "vx": cos(a) * s, "vy": sin(a) * s, "l": life * rnd(0.5, 1.0), "m": life, "c": c, "r": o.get("r", rnd(1.5, 3.5)), "g": o.get("g", 400.0), "add": o.get("add", false), "home": o.get("home", false)})
func banner(t, col := "#e6c47a") -> void:
	bannerText = t; bannerT = 3.2; bannerCol = col
func pBox() -> Dictionary: return {"x": P.x + 3, "y": P.y + 4, "w": P.w - 6, "h": P.h - 4}
func useSt(c, delay := 0.6) -> bool:
	if P.st < c: return false
	P.st -= c; P.stDelay = delay
	return true

func damagePlayer(dmg, fromX) -> bool:
	if P.inv > 0 or (state != "play" and state != "duel") or P.hp <= 0: return false
	P.hp = maxf(minf(P.hp, 25.0) if level == TUTORIAL else 0.0, P.hp - dmg); P.ghostT = 0.7; P.inv = 0.75
	var d = -1.0 if P.x + P.w / 2 < fromX else 1.0
	if P.act != null and P.act.type == "charge":
		P.msg = {"t": "Glut erloschen!", "time": 1.4}
		burst(P.x + P.w / 2, P.y - 10, "#ff7a2a", 14, 220, 0.5, {"add": true}); sfx.play("clang")
	if P.act != null and P.act.type == "heal" and not P.act.done:
		P.msg = {"t": "Heilung unterbrochen!", "time": 1.4}
		burst(P.x + P.w / 2 + P.face * 12, P.y + 4, "#ffb347", 14, 260, 0.5, {"add": true}); burst(P.x + P.w / 2 + P.face * 12, P.y + 4, "#d8e4f0", 8, 220, 0.4); sfx.play("clang")
	P.act = {"type": "hurt", "t": 0.0, "dur": 0.22}; P.vx = d * 330; P.vy = -300.0
	freeze = 0.09; shake = maxf(shake, 12); sfx.play("hurt")
	burst(P.x + P.w / 2, P.y + P.h / 2, "#0c0f1c", 26, 380, 0.7, {"g": 600.0}); burst(P.x + P.w / 2, P.y + P.h / 2, "#c8d8f0", 8, 300, 0.4)
	if P.hp <= 0: die()
	return true
func die() -> void:
	if state == "duel":
		duel.local_died(); return
	state = "dead"; stateT = 0.0; deaths += 1; sfx.play("die")
	timeScale = 1.0
func respawn() -> void:
	P.hp = P.maxHp; P.ghost = P.maxHp; P.st = P.maxSt; P.flasks = P.maxFlasks; P.act = null; P.vx = 0.0; P.vy = 0.0; P.inv = 1.0
	P.x = P.cp.x; P.y = P.cp.y; P.safe = P.cp.duplicate()
	P.buffT = 0.0; P.abCd = 0.0; inkDrops = []
	spawnEnemies(); spawnPickups(); shots = []; strokes = []; blasts = []
	if not bossDead:
		boss = makeBoss(); gateClosed = false
	state = "play"; stateT = 0.0; cam.x = clampf(P.x - VW / 2.0, 0, COLS * T - VW)

func hitEnemy(e, dmg, poiseDmg, dir) -> void:
	if e.get("duel", false):  # the other duellist: the hit is decided here and sent over the network
		duel.hit_opponent(dmg, poiseDmg, dir); return
	e.hp -= dmg; e.flash = 0.12; e.barT = 4.0; e.poise -= poiseDmg
	e.dmgNum.append({"v": dmg, "t": 1.2})
	var cx = e.x + e.w / 2; var cy = e.y + e.h / 2
	burst(cx, cy, "#3a1410" if e.t == "B" else "#1a1410", 14, 340, 0.6, {"ang": 0.0 if dir > 0 else PI, "spread": 0.9, "g": 700.0})
	burst(cx, cy, "#ffe2b0", 6, 380, 0.25, {"add": true, "r": 2.0})
	sfx.play("hit"); freeze = maxf(freeze, 0.06 if e.t == "B" else 0.05); shake = maxf(shake, 5)
	if e.poise <= 0 and e.hp > 0:
		e.poise = e.maxPoise
		if e.t == "B":
			if e.st in BOSSDEF[e.kind].stag:
				e.st = "stagger"; e.stT = 1.1; e.vx = 0.0
		else:
			e.st = "stagger"; e.stT = 0.6; e.vx = dir * 160
	if e.t == "f":
		e.vx = dir * 260; e.vy = -80.0
	if e.hp <= 0: killEnemy(e)
func killEnemy(e) -> void:
	if e.dead: return
	e.dead = true
	var cx = e.x + e.w / 2; var cy = e.y + e.h / 2
	if e.t == "B":
		bossDie(); return
	burst(cx, cy, "#0e0c0a", 30, 300, 0.9, {"g": 300.0, "r": 4.0})
	burst(cx, cy, "#9fd0ff", 14, 120, 1.2, {"add": true, "home": true, "g": 0.0, "r": 2.5})
func bossDie() -> void:
	bossDead = true; gateClosed = false; slowT = 2.2; timeScale = 0.3; shake = 24; sfx.play("bell")
	var cx = boss.x + boss.w / 2; var cy = boss.y + boss.h / 2
	burst(cx, cy, "#e6c47a", 60, 520, 1.6, {"add": true, "g": 100.0}); burst(cx, cy, "#1a1210", 50, 420, 1.4, {"r": 5.0})
	burst(cx, cy, "#9fd0ff", 40, 200, 2.0, {"add": true, "home": true, "g": 0.0, "r": 3.0})
	shots = []
	get_tree().create_timer(0.9).timeout.connect(func(): banner("FEIND BEZWUNGEN"))

# ---------------- player ----------------
func shoulder() -> Dictionary: return {"x": P.x + P.w / 2 + P.face * 4, "y": P.y + 18}
func aimAngle(useMouse := true) -> float:
	if useMouse and mouse.active:
		var s = shoulder()
		return atan2(mouse.y - s.y, mouse.x + cam.x - s.x)
	if held(K.up): return -PI / 2
	if held(K.down) and not P.ground: return PI / 2
	return 0.0 if P.face > 0 else PI
func faceAim(d) -> void:
	if mouse.active:
		var dx = mouse.x + cam.x - (P.x + P.w / 2)
		if absf(dx) > 6: P.face = signf(dx)
	elif d != 0: P.face = d
func hotMul() -> float:
	return HOT_MUL if (CH().id == "knight" and P.buffT > 0) else 1.0

func startAttack(heavy, combo := 0, useMouse := true) -> void:
	if heavy and P.mana < 1:
		P.manaFlash = 0.7; P.msg = {"t": "Kein Stern! Sammle blaue Sterne.", "time": 1.3}; sfx.play("clang"); return
	if not (useSt(CH().stHeavy, 0.9) if heavy else useSt(CH().stLight, 0.6)): return
	if heavy: P.mana -= 1
	var aim = aimAngle(useMouse)
	var co = cos(aim)
	if absf(co) > 0.15: P.face = signf(co)
	var sgn = P.face * (-1.0 if combo % 2 == 1 else 1.0)
	var half = 1.7 if heavy else 1.35
	var c3 = combo == 2
	var a = {"type": "atk", "t": 0.0, "heavy": heavy, "combo": combo, "aim": aim, "s0": aim - sgn * half, "s1": aim + sgn * half * 0.95, "down": (not P.ground) and sin(aim) > 0.55,
		"reach": CH().reach[1 if heavy else 0], "hitSet": {}, "queued": false, "bounced": false, "mouseNext": false,
		"wind": (0.24 if heavy else 0.06) * CH().atkTime, "active": (0.11 if heavy else 0.09) * CH().atkTime, "rec": (0.24 if heavy else 0.15) * CH().atkTime,
		"dmg": roundi((75 if heavy else (24 if c3 else 15)) * CH().dmgMul * hotMul()), "bolt": false, "poise": 60 if heavy else (16 if c3 else 10)}
	a.dur = a.wind + a.active + a.rec
	P.act = a

func tryAbility() -> void:
	if P.abCd > 0:
		P.abDeny = 0.4; sfx.play("deny")
		P.msg = {"t": "Fähigkeit bereit in %d s" % ceili(P.abCd), "time": 1.2}
		return
	var cost = P.maxSt * AB_COST
	if P.st < cost:
		P.stBlink = 1.2; sfx.play("deny")
		P.msg = {"t": "Nicht genug Ausdauer!", "time": 1.2}
		return
	P.st -= cost; P.stDelay = 0.9
	if CH().id == "knight":
		# hold the scythe up into the head flame; the buff starts when the charge completes
		P.act = {"type": "charge", "t": 0.0, "dur": CHARGE_DUR}
		sfx.play("ignite")
	else:
		P.buffT = AB_DUR; P.abCd = AB_CD
		sfx.play("coat"); shake = maxf(shake, 3)
		burst(P.x + P.w / 2 + P.face * 20, P.y + 16, "#141a3a", 26, 240, 0.6, {"g": 300.0, "r": 3.0})
		burst(P.x + P.w / 2 + P.face * 20, P.y + 16, "#5a7cff", 12, 200, 0.5, {"add": true, "g": 0.0})

func spawnInk(act) -> void:
	# fling ink off the coated blade in the direction of the swing
	var s = shoulder()
	var n = 7 if act.heavy else 5
	for i in range(n):
		var a = act.aim + rnd(-0.32, 0.32)
		var sp = rnd(520, 760) * (1.1 if act.heavy else 1.0)
		var d0 = rnd(30, 60)
		inkDrops.append({"x": s.x + cos(a) * d0, "y": s.y + sin(a) * d0, "vx": cos(a) * sp + P.vx * 0.3, "vy": sin(a) * sp - 60, "r": rnd(3.5, 6.0), "life": 1.3, "dead": false})

func updateInk(dt) -> void:
	var targets = enemies + [boss] if (boss.st != "dormant" and not bossDead and not boss.ghostly) else enemies
	for d in inkDrops:
		d.vy = minf(d.vy + 900 * dt, 900.0); d.x += d.vx * dt; d.y += d.vy * dt; d.life -= dt
		if randf() < 0.35: parts.append({"x": d.x, "y": d.y, "vx": 0.0, "vy": 0.0, "l": 0.25, "m": 0.25, "c": "#10152e", "r": d.r * 0.6, "g": 0.0, "add": false, "home": false})
		if d.life <= 0: d.dead = true; continue
		if solid(floori(d.x / T), floori(d.y / T)):
			d.dead = true; burst(d.x, d.y, "#141a3a", 6, 120, 0.35, {"g": 500.0}); continue
		for e in targets:
			if e.dead or not inRect(d, e, d.r): continue
			d.dead = true
			var fresh = e.slowT <= 0
			e.slowT = maxf(e.slowT, 2.0 if e.t == "B" else INK_SLOW_T)
			burst(d.x, d.y, "#141a3a", 10, 200, 0.5, {"g": 500.0, "r": 3.0}); burst(d.x, d.y, "#6a8cff", 4, 140, 0.3, {"add": true})
			if fresh: sfx.play("splat")
			break
	inkDrops = inkDrops.filter(func(d): return not d.dead)

func slowedDt(e, dt) -> float:
	if e.slowT <= 0: return dt
	e.slowT -= dt
	if randf() < 0.3: parts.append({"x": e.x + rnd(4, e.w - 4), "y": e.y + rnd(e.h * 0.3, e.h), "vx": 0.0, "vy": rnd(10, 40), "l": rnd(0.4, 0.8), "m": 0.8, "c": "#0e1230", "r": rnd(2, 3.5), "g": 500.0, "add": false, "home": false})
	return dt * INK_SLOW

func updatePlayer(dt) -> void:
	var L = held(K.left); var R = held(K.right)
	var dirIn = (1.0 if R else 0.0) - (1.0 if L else 0.0)
	P.jbuf = 0.12 if hit(K.jump) else P.jbuf - dt
	P.inv -= dt; P.stDelay -= dt; P.manaFlash -= dt
	P.abCd = maxf(0.0, P.abCd - dt); P.buffT = maxf(0.0, P.buffT - dt); P.stBlink -= dt; P.abDeny -= dt
	if P.ghostT > 0: P.ghostT -= dt
	else: P.ghost = maxf(P.hp, P.ghost - 40 * dt)
	var a = P.act
	if a == null:
		if P.stDelay <= 0: P.st = minf(P.maxSt, P.st + 70 * dt)
	if hit(K.light): P.abuf = 0.2; P.abufHeavy = false; P.abufMouse = hit(["Mouse0"])
	if hit(K.heavy): P.abuf = 0.2; P.abufHeavy = true; P.abufMouse = hit(["Mouse2"])
	if hit(K.roll): P.dbuf = 0.15
	P.abuf -= dt; P.dbuf -= dt; P.dashCd -= dt
	var ng = []
	for g in P.ghosts:
		g.l -= dt
		if g.l > 0: ng.append(g)
	P.ghosts = ng
	var canDash = a == null or a.type == "atk" or a.type == "plunge" or (a.type == "hurt" and a.t > 0.12)
	if P.dbuf > 0 and canDash and P.dashCd <= 0 and (P.ground or P.airRoll) and P.st >= 18:
		P.dbuf = 0.0; useSt(18, 0.5)
		P.act = {"type": "dash", "t": 0.0, "dur": CH().dashDur, "d": dirIn if dirIn != 0 else P.face}; P.face = P.act.d; P.dashCd = 0.3
		if not P.ground: P.airRoll = false
		sfx.play("dash"); shake = maxf(shake, 2)
		burst(P.x + P.w / 2, P.y + P.h / 2, "#9fc4ff", 10, 260, 0.3, {"add": true, "ang": PI if P.face > 0 else 0.0, "spread": 0.4, "g": 0.0})
	elif P.abuf > 0 and a == null:
		P.abuf = 0.0
		if dirIn != 0 and not P.abufMouse: P.face = dirIn
		startAttack(P.abufHeavy, 0, P.abufMouse)
		if P.act != null and (P.act.type == "atk" or P.act.type == "plunge"): sfx.play("heavy" if P.act.heavy else "swing")
	elif P.abuf > 0 and not P.abufHeavy and a != null and a.type == "atk" and not a.heavy and a.combo < 2 and a.t > a.wind * 0.5:
		a.queued = true; P.abuf = 0.0; a.mouseNext = P.abufMouse
	elif hit(K.ability) and a == null:
		tryAbility()
	elif hit(K.heal) and a == null and P.ground and P.flasks > 0:
		P.act = {"type": "heal", "t": 0.0, "dur": 0.8, "done": false}; P.flasks -= 1
	elif hit(K.up) and a == null and P.ground:
		for s in shrines:
			if absf(P.x + P.w / 2 - s.x) < 50 and absf(P.y + P.h - s.y) < 20:
				rest(s); break
	if P.jbuf > 0 and P.coyote > 0 and P.act != null and P.act.type == "atk" and P.act.t > P.act.wind + P.act.active: P.act = null

	var act = P.act
	if act != null: act.t += dt
	if act != null and act.type == "dash":
		P.vx = act.d * 860; P.vy = 0.0; P.inv = maxf(P.inv, 0.03)
		P.ghosts.append({"x": P.x, "y": P.y, "f": P.face, "l": 0.22})
		if act.t >= act.dur:
			P.act = null; P.vx = act.d * 320
	elif act != null and act.type == "atk":
		var ph = 0 if act.t < act.wind else (1 if act.t < act.wind + act.active else 2)
		if P.ground: P.vx *= 0.78
		else: P.vx = dirIn * 300
		if ph == 1 and P.ground and absf(cos(act.aim)) > 0.5: P.vx = signf(cos(act.aim)) * (200 if act.heavy else (220 if act.combo == 2 else 110))
		P.vy = minf(P.vy + 2300 * dt, 950.0)
		if ph == 1:
			if act.heavy and not act.bolt: castSpecial(act)
			doHits(act)
		if ph == 1 and not act.get("inked", false) and CH().id == "tint" and P.buffT > 0:
			act.inked = true; spawnInk(act)
		if ph == 2 and act.queued:
			var c = act.combo + 1
			startAttack(false, c, act.mouseNext)
			if P.act != act: sfx.play("swing")
			else:
				act.queued = false
				if act.t >= act.dur: P.act = null
		elif act.t >= act.dur: P.act = null
	elif act != null and act.type == "plunge":
		P.vx = P.face * 40; P.vy = 760.0
		doHits(act)
		if P.act == act and spikeHit(atkBox(act)): pogo()
	elif act != null and act.type == "charge":
		P.vx *= 0.8; P.vy = minf(P.vy + 2300 * dt, 950.0)
		var k = act.t / act.dur
		var hx = P.x + P.w / 2; var hy = P.y - 12
		if randf() < 0.5 + k: parts.append({"x": hx + rnd(-4, 4), "y": hy, "vx": rnd(-30, 30) + P.face * 20, "vy": rnd(-260, -140), "l": rnd(0.3, 0.6), "m": 0.6, "c": "#ff8a2a" if randf() < 0.6 else "#ffd166", "r": rnd(1.5, 3), "g": -50.0, "add": true, "home": false})
		shake = maxf(shake, k * 2.5)
		if act.t >= act.dur:
			P.act = null; P.buffT = AB_DUR; P.abCd = AB_CD; flashT = 0.5; shake = maxf(shake, 8); sfx.play("blaze")
			var bx = P.x + P.w / 2 + P.face * 10; var by = P.y - 50
			burst(bx, by, "#ff6a1a", 34, 380, 0.7, {"add": true, "g": -100.0}); burst(bx, by, "#ffe2a0", 14, 260, 0.4, {"add": true})
	elif act != null and act.type == "heal":
		P.vx = dirIn * 90; faceAim(dirIn); P.vy = minf(P.vy + 2300 * dt, 950.0)
		if not act.done and act.t > 0.55:
			act.done = true; P.hp = minf(P.maxHp, P.hp + 50); P.ghost = maxf(P.ghost, P.hp); sfx.play("heal")
			burst(P.x + P.w / 2, P.y + 10, "#ffb347", 20, 120, 0.9, {"add": true, "g": -120.0})
		if act.t >= act.dur: P.act = null
	elif act != null and (act.type == "hurt" or act.type == "rest"):
		if act.type == "rest": P.vx = 0.0
		else: P.vx *= 0.9
		P.vy = minf(P.vy + 2300 * dt, 950.0)
		if act.t >= act.dur: P.act = null
	else:
		P.vx = dirIn * CH().speed; faceAim(dirIn)
		P.vy = minf(P.vy + 2300 * dt * (2.6 if (P.vy < 0 and not held(K.jump)) else (1.18 if P.vy > 0 else 1.0)), 950.0)
		if P.jbuf > 0 and P.coyote > 0:
			P.vy = -850.0; P.jbuf = 0.0; P.coyote = 0.0; burst(P.x + P.w / 2, P.y + P.h, "#5a6070", 8, 120, 0.35, {"g": 100.0})
		P.run += absf(P.vx) * dt

	var wasGround = P.ground
	mv(P, dt)
	if P.ground:
		P.coyote = 0.12; P.airRoll = true
		if P.act != null and P.act.type == "plunge":
			P.act = null; shake = 6; burst(P.x + P.w / 2, P.y + P.h, "#5a6070", 14, 220, 0.4, {"g": 200.0})
		if not wasGround: burst(P.x + P.w / 2, P.y + P.h, "#5a6070", 6, 110, 0.35, {"g": 150.0})
		var fx = floori((P.x + P.w / 2) / T)
		var fy = floori((P.y + P.h) / T) - 1
		if tile(fx - 1, fy) != "^" and tile(fx + 1, fy) != "^" and rawTile(fx - 1, fy + 1) == "#" and rawTile(fx + 1, fy + 1) == "#" and not gateClosed: P.safe = {"x": P.x, "y": P.y}
		if gateClosed and P.x > (GATE_COL + 1) * T: P.safe = {"x": P.x, "y": P.y}
	else: P.coyote -= dt

	if spikeHit({"x": P.x + 4, "y": P.y + 4, "w": P.w - 8, "h": P.h - 4}) or P.y > ROWS * T:
		P.inv = 0.0
		if damagePlayer(25, P.x + P.w / 2 + P.face * 10) and state == "play":
			P.x = P.safe.x; P.y = P.safe.y; P.vx = 0.0; P.vy = 0.0; P.act = null

	var A = P.act
	P.swPrev = P.swAng
	if A != null and A.type == "atk":
		if A.t < A.wind: P.swAng = angLerp(P.swAng, A.s0, minf(1.0, dt * 30))
		else: P.swAng = A.s0 + (A.s1 - A.s0) * clampf((A.t - A.wind) / A.active, 0, 1)
		P.trail = 1 if (A.t >= A.wind and A.t < A.wind + A.active + 0.06) else 0
	elif A != null and A.type == "charge":
		P.swAng = angLerp(P.swAng, -PI / 2 - P.face * 0.22, minf(1.0, dt * 14)); P.trail = 0
	else:
		P.swAng = angLerp(P.swAng, aimAngle(), minf(1.0, dt * 20)); P.trail = 0
	if CH().id == "tint" and P.buffT > 0 and randf() < 0.3:
		var bs = shoulder(); var bd = rnd(20, 60)
		parts.append({"x": bs.x + cos(P.swAng) * bd, "y": bs.y + sin(P.swAng) * bd + 3, "vx": 0.0, "vy": rnd(20, 60), "l": rnd(0.3, 0.6), "m": 0.6, "c": "#0b0f24", "r": rnd(1.5, 2.8), "g": 700.0, "add": false, "home": false})

func atkBox(a) -> Dictionary:
	var f = P.face
	if a.get("dir", "") == "up": return {"x": P.x - 40, "y": P.y - 124, "w": P.w + 80, "h": 128.0}
	var w = 156.0 if a.heavy else 123.0
	var h = 86.0 if a.heavy else 72.0
	return {"x": P.x + P.w - 8, "y": P.y - 22, "w": w, "h": h} if f > 0 else {"x": P.x - w + 8, "y": P.y - 22, "w": w, "h": h}
func maxCharges() -> int: return CH().charges
func spawnPickups() -> void:
	pickups = []
	for e in ENTS:
		if e.t == "o" or (e.t == "o3" and maxCharges() >= 3): pickups.append({"x": e.x * T + 12, "y": e.y * T + 12, "w": 16.0, "h": 16.0, "ph": rnd(0, 6), "v": 1, "got": false})

func castSpecial(act) -> void:
	if CH().element == "fire": castFire(act)
	else: castInkStroke(act)

# the candle knight's strong attack: three bursts of fire along the swing, which set foes alight
func castFire(act) -> void:
	act.bolt = true
	var s = shoulder()
	var o = Vector2(s.x, s.y)
	var dir = Vector2(cos(act.aim), sin(act.aim))
	var hit_ids = {}  # shared: one cast hurts each foe once
	for i in range(3):
		var p = o + dir * (act.reach - 45.0 + i * 90.0)
		blasts.append({"p": p, "delay": i * 0.08, "t": 0.6, "r": 72.0, "hit": hit_ids, "done": false, "dmg": roundi(50 * CH().dmgMul * hotMul()), "side": P.face})
	flashT = maxf(flashT, 0.18); shake = maxf(shake, 13); sfx.play("fire")
	if state == "duel": duel.send_cast("fire", blasts.slice(blasts.size() - 3).map(func(b): return b.p), P.face)

func updateBlasts(dt) -> void:
	for f in blasts:
		if f.delay > 0:
			f.delay -= dt; continue
		if not f.done:
			f.done = true
			var pool = enemies + [boss] if (boss.st != "dormant" and not bossDead and not boss.ghostly) else enemies
			for e in pool:
				if e.dead or f.hit.has(e.id): continue
				var near = Vector2(clampf(f.p.x, e.x, e.x + e.w), clampf(f.p.y, e.y, e.y + e.h))
				if near.distance_to(f.p) < f.r:
					f.hit[e.id] = true
					e.burn = 2.0; e.burnT = 0.4
					hitEnemy(e, f.dmg, 25, f.side)
			for sh in shots:
				if (sh.k == "arrow" or sh.k == "page" or sh.k == "shard") and Vector2(sh.x, sh.y).distance_to(f.p) < f.r: sh.dead = true
			burst(f.p.x, f.p.y, "#ff9a3a", 20, 330, 0.6, {"add": true, "g": -160.0, "r": 3.0})
			burst(f.p.x, f.p.y, "#2a1a14", 8, 180, 0.7, {"g": -60.0, "r": 4.0})
			shake = maxf(shake, 6)
		f.t -= dt
	blasts = blasts.filter(func(f): return f.t > 0)
	# burning foes keep taking damage for two seconds
	var all = enemies + [boss] if not bossDead else enemies
	for e in all:
		if e.dead or e.burn <= 0 or e.get("duel", false): continue
		e.burn -= dt; e.burnT -= dt
		if e.burnT <= 0:
			e.burnT = 0.4; e.hp -= 7; e.barT = 3.0; e.dmgNum.append({"v": 7, "t": 1.0})
			burst(e.x + e.w / 2, e.y + e.h / 2, "#ffb347", 5, 120, 0.5, {"add": true, "g": -200.0})
			if e.hp <= 0: killEnemy(e)
	enemies = enemies.filter(func(e): return not e.dead)

# Tintling's strong attack: one long brush stroke of ink races forward, through every foe in its path.
# Each foe already painted makes it hit the next one harder, and everyone it touches is slowed.
func castInkStroke(act) -> void:
	act.bolt = true
	var s = shoulder()
	var dir = Vector2(cos(act.aim), sin(act.aim))
	strokes.append({"o": Vector2(s.x, s.y) + dir * 26.0, "dir": dir, "len": 0.0, "max": 640.0, "t": 0.75, "hit": {}, "count": 0, "seed": randi() % 997,
		"dmg": 52 * CH().dmgMul, "side": P.face, "done": false})
	flashT = maxf(flashT, 0.08); shake = maxf(shake, 8); sfx.play("ink")
	if state == "duel": duel.send_cast("ink", [strokes[strokes.size() - 1].o, dir], P.face)

func updateStrokes(dt) -> void:
	for k in strokes:
		if not k.done:
			var old = k.len
			k.len = minf(k.max, k.len + 1500.0 * dt)
			var head = k.o + k.dir * k.len
			var pool = enemies + [boss] if (boss.st != "dormant" and not bossDead and not boss.ghostly) else enemies
			for e in pool:
				if e.dead or k.hit.has(e.id): continue
				var mid = Vector2(e.x + e.w / 2, e.y + e.h / 2)
				var near = Geometry2D.get_closest_point_to_segment(mid, k.o, head)
				var box_pt = Vector2(clampf(near.x, e.x, e.x + e.w), clampf(near.y, e.y, e.y + e.h))
				if box_pt.distance_to(near) <= STROKE_WIDTH / 2:
					k.hit[e.id] = true
					var dmg = roundi(k.dmg * (1.0 + 0.3 * k.count))  # +30 % per foe already hit
					k.count += 1
					e.slow = 2.5
					hitEnemy(e, dmg, 25, k.side)
					burst(near.x, near.y, "#2a1a6a", 18, 300, 0.7, {"g": 500.0, "r": 4.0})
			for sh in shots:
				if (sh.k == "arrow" or sh.k == "page" or sh.k == "shard") and Geometry2D.get_closest_point_to_segment(Vector2(sh.x, sh.y), k.o, head).distance_to(Vector2(sh.x, sh.y)) < STROKE_WIDTH / 2:
					sh.dead = true
			if randf() < 0.8: burst(head.x, head.y, "#1a1250", 2, 160, 0.5, {"g": 600.0, "r": 3.5})
			# walls and floors stop the brush
			var wall = false
			var d = old
			while d <= k.len and not wall:
				var q = k.o + k.dir * d
				if solid(floori(q.x / T), floori(q.y / T)):
					wall = true; k.len = d
				d += 16.0
			if wall or k.len >= k.max:
				k.done = true
				var end = k.o + k.dir * k.len
				burst(end.x, end.y, "#241660", 22, 340, 0.7, {"g": 600.0, "r": 4.0})
		else:
			k.t -= dt
	strokes = strokes.filter(func(k): return k.t > 0)

func bounce(act) -> void:
	act.bounced = true; P.vy = -520.0; P.airRoll = true; P.coyote = 0.0; P.st = minf(P.maxSt, P.st + 8); shake = maxf(shake, 3)
	burst(P.x + P.w / 2, P.y + P.h + 14, "#ffffff", 10, 240, 0.25, {"add": true})
func pogo() -> void:
	P.act = null; P.vy = -650.0; P.airRoll = true; P.st = minf(P.maxSt, P.st + 10)
	burst(P.x + P.w / 2, P.y + P.h + 10, "#ffffff", 8, 220, 0.25, {"add": true})
func inRect(p, r, pad := 6.0) -> bool:
	return p.x > r.x - pad and p.x < r.x + r.w + pad and p.y > r.y - pad and p.y < r.y + r.h + pad
func swingPoints(act) -> Array:
	var s = shoulder()
	var pts = []
	var a0 = act.s0
	var a1 = P.swAng
	for i in range(11):
		var a = a0 + (a1 - a0) * i / 10.0
		for r in [22.0, 48.0, 76.0, 100.0, act.reach]:
			pts.append({"x": s.x + cos(a) * r, "y": s.y + sin(a) * r})
	return pts
func doHits(act) -> void:
	var pts = swingPoints(act)
	var sh = shoulder()
	var targets = enemies + [boss] if (boss.st != "dormant" and not bossDead and not boss.ghostly) else enemies
	for e in targets:
		if e.dead or act.hitSet.has(e.id): continue
		var ok = false
		for p in pts:
			if inRect(p, e): ok = true; break
		if not ok: continue
		act.hitSet[e.id] = true
		hitEnemy(e, act.dmg, act.get("poise", 8), sgo(e.x + e.w / 2 - sh.x, P.face))
		if CH().id == "knight" and P.buffT > 0: burst(e.x + e.w / 2, e.y + e.h / 2, "#ff6a1a", 14, 320, 0.45, {"add": true, "g": 200.0})
		if act.down and not act.bounced: bounce(act)
	if act.down and not act.bounced:
		for p in pts:
			if tile(floori(p.x / T), floori(p.y / T)) == "^":
				bounce(act); break
	for s in shots:
		if (s.k == "arrow" or s.k == "page") and not s.dead:
			for p in pts:
				if inRect(p, s, 8.0):
					s.dead = true; sfx.play("clang"); burst(s.x, s.y, "#ffe2b0", 10, 260, 0.3, {"add": true}); break
func rest(s) -> void:
	P.act = {"type": "rest", "t": 0.0, "dur": 1.1}; P.cp = {"x": s.x - P.w / 2, "y": s.y - P.h}
	P.hp = P.maxHp; P.ghost = P.maxHp; P.st = P.maxSt; P.flasks = P.maxFlasks; spawnEnemies(); shots = []
	sfx.play("rest"); burst(s.x, s.y - 80, "#ffb347", 40, 200, 1.2, {"add": true, "g": -80.0})
	if not s.lit:
		s.lit = true; banner("LATERNE ENTZÜNDET")
	else: banner("RAST", "#cdbf9e")

# ---------------- shots ----------------
func mkshot(d: Dictionary) -> Dictionary:
	var s = {"k": "", "x": 0.0, "y": 0.0, "w": 0.0, "h": 0.0, "vx": 0.0, "vy": 0.0, "g": 0.0, "dmg": 0, "dead": false, "delay": 0.0, "life": 0.0, "homeT": 0.0, "sp": 0.0, "rot": 0.0, "gy": 0.0,
		"orbit": false, "ang": 0.0, "cx": 0.0, "cy": 0.0, "r": 0.0, "vr": 0.0, "big": 0, "from": 0.0, "high": false, "dir": 1.0, "seed": 0}
	s.merge(d, true)
	shots.append(s)
	return s

# ---------------- enemies ----------------
func updateEnemy(e, dt) -> void:
	e.flash -= dt; e.ph += dt; e.barT -= dt; e.stT -= dt; e.cd -= dt
	e.poise = minf(e.maxPoise, e.poise + 6 * dt)
	if e.ghost > e.hp: e.ghost = maxf(e.hp, e.ghost - 30 * dt)
	for n in e.dmgNum: n.t -= dt
	e.dmgNum = e.dmgNum.filter(func(n): return n.t > 0)
	var ex = e.x + e.w / 2; var ey = e.y + e.h / 2; var px = P.x + P.w / 2; var py = P.y + P.h / 2
	var dx = px - ex; var dy = py - ey; var adx = absf(dx)
	var alive = P.hp > 0 and state == "play"
	if e.t == "h":
		var aware = alive and adx < 380 and absf(dy) < 110
		if e.st == "idle":
			e.vx = e.dir * 35
			if edgeAhead(e) or e.hitWall != 0: e.dir *= -1
			if aware: e.st = "chase"
			e.arm = 0.9
		elif e.st == "chase":
			e.dir = sgo(dx, e.dir); e.arm = lerpf(e.arm, 0.6, dt * 5)
			if adx < 66 and e.cd <= 0:
				e.st = "wind"; e.stT = 0.52; e.vx = 0.0
			else: e.vx = 0.0 if (adx < 50 or edgeAhead(e)) else e.dir * 88
			if not aware and adx > 520: e.st = "idle"
		elif e.st == "wind":
			e.vx = 0.0; e.arm = lerpf(e.arm, -2.3, dt * 8)
			if e.stT <= 0:
				e.st = "swing"; e.stT = 0.16; e.hitDone = false; e.vx = e.dir * 170
		elif e.st == "swing":
			e.arm = lerpf(-2.3, 1.4, 1 - e.stT / 0.16); e.vx *= 0.85
			var hb = {"x": e.x + e.w - 6, "y": e.y - 6, "w": 64.0, "h": 52.0} if e.dir > 0 else {"x": e.x - 58, "y": e.y - 6, "w": 64.0, "h": 52.0}
			if not e.hitDone and overlap(hb, pBox()):
				e.hitDone = true; damagePlayer(22, ex)
			if e.stT <= 0:
				e.st = "rec"; e.stT = 0.6; e.cd = rnd(0.4, 1.0)
		elif e.st == "rec":
			e.vx = 0.0; e.arm = 1.4
			if e.stT <= 0: e.st = "chase"
		elif e.st == "stagger":
			e.vx *= 0.9; e.arm = 1.2
			if e.stT <= 0: e.st = "chase"
		e.vy = minf(e.vy + 2000 * dt, 900.0)
	elif e.t == "a":
		var aware2 = alive and adx < 640 and absf(dy) < 240
		if e.st == "idle":
			e.vx = 0.0
			if aware2:
				e.st = "aim"; e.stT = 1.0
		elif e.st == "aim":
			e.dir = sgo(dx, e.dir); e.vx = 0.0
			var e2 = e.duplicate(); e2.dir = -e.dir
			if adx < 120 and e.cd <= 0 and not edgeAhead(e2):
				e.st = "step"; e.stT = 0.3; e.vx = -e.dir * 230; e.cd = 2.0
			elif e.stT <= 0:
				var ang = atan2(py - (e.y + 14), dx)
				mkshot({"k": "arrow", "x": ex + e.dir * 14, "y": e.y + 14, "w": 22.0, "h": 4.0, "vx": cos(ang) * 560, "vy": sin(ang) * 560, "dmg": 16, "ang": ang})
				sfx.play("arrow"); e.st = "rec"; e.stT = 0.9
			if not aware2: e.st = "idle"
		elif e.st == "step":
			e.vx *= 0.9
			if e.stT <= 0:
				e.st = "aim"; e.stT = 0.7
		elif e.st == "rec":
			e.vx = 0.0
			if e.stT <= 0:
				e.st = "aim"; e.stT = 1.3
		elif e.st == "stagger":
			e.vx *= 0.9
			if e.stT <= 0:
				e.st = "aim"; e.stT = 0.8
		e.vy = minf(e.vy + 2000 * dt, 900.0)
	elif e.t == "f":
		var dist = Vector2(dx, dy).length()
		if e.st == "idle":
			var tx = e.hx + sin(e.ph * 0.7) * 70; var ty = e.hy + sin(e.ph * 1.6) * 24
			e.vx += ((tx - e.x) * 2 - e.vx) * 2 * dt; e.vy += ((ty - e.y) * 2 - e.vy) * 2 * dt
			if alive and dist < 360 and e.cd <= 0:
				e.st = "wind"; e.stT = 0.5
		elif e.st == "wind":
			e.vx *= 0.9; e.vy = lerpf(e.vy, -60.0, dt * 4)
			if e.stT <= 0:
				e.st = "dive"; e.stT = 0.6
				var a = atan2(dy, dx)
				e.vx = cos(a) * 430; e.vy = sin(a) * 430
		elif e.st == "dive":
			if overlap(pBox(), e): damagePlayer(14, ex)
			if e.stT <= 0 or e.hitWall != 0:
				e.st = "back"; e.stT = 1.0
		elif e.st == "back":
			var a2 = atan2(P.y - 170 - e.y, dx)
			e.vx = lerpf(e.vx, cos(a2) * 170, dt * 3); e.vy = lerpf(e.vy, sin(a2) * 170, dt * 3)
			if e.stT <= 0:
				e.st = "wind" if dist < 420 else "idle"; e.stT = 0.5; e.cd = 0.6; e.hx = e.x; e.hy = e.y
		elif e.st == "stagger":
			e.vx *= 0.92; e.vy *= 0.92
			if e.stT <= 0:
				e.st = "back"; e.stT = 0.6
		e.dir = sgo(dx, 1.0)
	mv(e, dt)
	if e.t != "f" and spikeHit(e):
		e.hp = 0.0; killEnemy(e)
	if not e.dead and e.st != "stagger" and overlap(pBox(), {"x": e.x + 4, "y": e.y + 4, "w": e.w - 8, "h": e.h - 6}): damagePlayer(10 if e.t == "a" else 12, ex)

# ---------------- bosses ----------------
func pickAttack(b, list):
	var opts = list.filter(func(a): return a != b.last and a != b.last2)
	if opts.is_empty(): opts = list.filter(func(a): return a != b.last)
	if opts.is_empty(): opts = list
	var a = opts[randi() % opts.size()]
	b.last2 = b.last; b.last = a
	return a
func morgNext(b) -> void:
	var adx = absf(P.x + P.w / 2 - b.x - b.w / 2)
	b.dir = sgo(P.x + P.w / 2 - b.x - b.w / 2, b.dir)
	var m = 0.78 if b.phase == 2 else 1.0
	var list = ["slam", "charge"] if adx > 380 else (["sweep", "slam"] if adx < 180 else ["sweep", "charge", "slam"])
	if b.phase == 2: list.append("toll")
	var a = pickAttack(b, list)
	if a == "sweep": b.st = "sweepW"; b.stT = 0.75 * m
	elif a == "slam": b.st = "slamW"; b.stT = 0.6 * m
	elif a == "charge": b.st = "chargeW"; b.stT = 0.6 * m
	else: b.st = "tollW"; b.stT = 0.9
func shockwaves(b, n, dmg := 22) -> void:
	var gy = b.y + b.h - 36
	for d in [-1, 1]:
		mkshot({"k": "wave", "x": b.x + b.w / 2 + d * 40 - 17, "y": gy, "w": 34.0, "h": 36.0, "vx": d * 430.0, "dmg": dmg, "life": 1.6, "big": n, "from": b.x + b.w / 2 + d * 40})

func updateMorgrim(b, dt) -> void:
	if b.st == "dormant":
		b.ph += dt
		if P.x > (GATE_COL + 3) * T and state == "play":
			b.st = "intro"; b.stT = 2.4; gateClosed = true; sfx.play("bell"); shake = 10
		b.vy = minf(b.vy + 2200 * dt, 1000.0); mv(b, dt); return
	if b.dead: return
	b.flash -= dt; b.ph += dt; b.stT -= dt; b.poise = minf(b.maxPoise, b.poise + 10 * dt)
	if b.ghost > b.hp: b.ghost = maxf(b.hp, b.ghost - 60 * dt)
	for n in b.dmgNum: n.t -= dt
	b.dmgNum = b.dmgNum.filter(func(n): return n.t > 0)
	var m = 1.3 if b.phase == 2 else 1.0
	var bx = b.x + b.w / 2; var px = P.x + P.w / 2
	if b.phase == 1 and b.hp < b.maxHp / 2 and not (b.st in ["slamA", "charge", "sweep"]):
		b.phase = 2; b.st = "roar"; b.stT = 1.7; sfx.play("bell"); b.vx = 0.0
	if b.waveT > 0:
		b.waveT -= dt
		if b.waveT <= 0: shockwaves(b, 2, 18)
	var contact = func(dmg):
		if overlap(pBox(), {"x": b.x + 10, "y": b.y + 10, "w": b.w - 20, "h": b.h - 10}): damagePlayer(dmg, bx)
	match b.st:
		"intro":
			b.vx = 0.0; b.club = lerpf(b.club, sin(b.ph * 2) * 0.3 - 0.6, dt * 3)
			if b.stT <= 0: b.st = "walk"; b.stT = 0.6
		"walk":
			b.dir = sgo(px - bx, b.dir); b.vx = b.dir * 95 * m if absf(px - bx) > 90 else 0.0; b.club = lerpf(b.club, -0.3, dt * 4)
			if b.stT <= 0: morgNext(b)
		"sweepW":
			b.vx = 0.0; b.club = lerpf(b.club, -2.5, dt * 6)
			if b.stT <= 0:
				b.st = "sweep"; b.stT = 0.22; b.hitDone = false; sfx.play("heavy")
		"sweep":
			b.club = lerpf(-2.5, 1.5, 1 - maxf(0, b.stT) / 0.22); b.vx = b.dir * 240
			var hb = {"x": b.x + b.w - 30, "y": b.y - 20, "w": 170.0, "h": b.h + 20} if b.dir > 0 else {"x": b.x - 140, "y": b.y - 20, "w": 170.0, "h": b.h + 20}
			if not b.hitDone and overlap(hb, pBox()):
				b.hitDone = true; damagePlayer(26, bx)
			if b.stT <= 0:
				b.st = "sweepR"; b.stT = 0.7 / m; shake = maxf(shake, 6); burst(bx + b.dir * 120, b.y + b.h, "#5a6070", 16, 260, 0.5, {"g": 300.0})
		"sweepR":
			b.vx = 0.0
			if b.stT <= 0:
				if b.phase == 2 and b.combo == 0:
					b.combo = 1; b.dir = sgo(px - bx, b.dir); b.st = "sweepW"; b.stT = 0.4
				else:
					b.combo = 0; b.st = "walk"; b.stT = rnd(0.4, 0.9)
		"slamW":
			b.vx = 0.0; b.club = lerpf(b.club, -2.9, dt * 6)
			if b.stT <= 0:
				var tt = 0.9
				b.st = "slamA"; b.vy = -980.0; b.vx = clampf((px - bx) / tt, -640, 640); b.ground = false
		"slamA":
			b.club = -2.9; contact.call(24)
			if b.ground and b.vy >= 0:
				b.st = "slamR"; b.stT = 0.9 / m; b.vx = 0.0; land(b)
		"slamR":
			b.vx = 0.0; b.club = lerpf(b.club, 1.6, dt * 14)
			if b.stT <= 0: b.st = "walk"; b.stT = rnd(0.3, 0.8)
		"chargeW":
			b.vx = 0.0; b.dir = sgo(px - bx, b.dir); b.club = lerpf(b.club, -1.2, dt * 6)
			if randf() < 0.5: burst(bx - b.dir * 30, b.y + b.h, "#5a6070", 1, 120, 0.4, {"g": 200.0})
			if b.stT <= 0: b.st = "charge"; b.stT = 1.3
		"charge":
			b.vx = b.dir * 570 * m; contact.call(22)
			if randf() < 0.7: burst(bx - b.dir * 40, b.y + b.h, "#5a6070", 1, 160, 0.4, {"g": 200.0})
			if b.hitWall != 0:
				b.st = "stun"; b.stT = 1.5; shake = 18; sfx.play("slam"); burst(bx + b.dir * 50, b.y + 40, "#8a90a0", 30, 360, 0.7)
			elif b.stT <= 0: b.st = "walk"; b.stT = 0.5
		"stun":
			b.vx = 0.0; b.club = lerpf(b.club, 1.8, dt * 5)
			if b.stT <= 0: b.st = "walk"; b.stT = 0.4
		"tollW":
			b.vx = 0.0; b.club = lerpf(b.club, -3.0, dt * 5); shake = maxf(shake, 2)
			if b.stT <= 0:
				b.st = "toll"; b.stT = 0.9; sfx.play("bell"); flashT = 0.5; shake = 10
				mkshot({"k": "ring", "cx": bx, "cy": b.y + 30, "r": 30.0, "vr": 380.0, "life": 1.7, "dmg": 18})
				get_tree().create_timer(0.45).timeout.connect(func():
					if not bossDead and boss == b: mkshot({"k": "ring", "cx": b.x + b.w / 2, "cy": b.y + 30, "r": 30.0, "vr": 300.0, "life": 2.0, "dmg": 18}))
		"toll":
			b.vx = 0.0; b.club = lerpf(b.club, 0.8, dt * 4)
			if b.stT <= 0: b.st = "walk"; b.stT = 0.6
		"roar":
			b.vx = 0.0; shake = maxf(shake, 6); b.club = lerpf(b.club, -1.5, dt * 3)
			if randf() < 0.8: burst(bx + rnd(-60, 60), b.y + rnd(0, b.h), "#ff7a3a", 1, 80, 1.2, {"add": true, "g": -150.0})
			if b.stT <= 0: b.st = "walk"; b.stT = 0.5
		"stagger":
			b.vx = 0.0; b.club = lerpf(b.club, 1.7, dt * 6)
			if b.stT <= 0: b.st = "walk"; b.stT = 0.3
	if b.phase == 2 and randf() < 0.3: burst(bx + rnd(-40, 40), b.y + rnd(10, 60), "#ff7a3a", 1, 50, 1.0, {"add": true, "g": -120.0, "r": 2.0})
	b.vy = minf(b.vy + 2200 * dt, 1100.0)
	mv(b, dt)
func land(b) -> void:
	flashT = 0.25; shake = 22; sfx.play("slam"); sfx.play("fire"); shockwaves(b, 1, 18)
	if b.phase == 2: b.waveT = 0.3
	burst(b.x + b.w / 2, b.y + b.h, "#6a7080", 40, 420, 0.7, {"g": 400.0, "r": 4.0})

func bossTick(b, dt) -> void:
	b.flash -= dt; b.ph += dt; b.stT -= dt; b.poise = minf(b.maxPoise, b.poise + 10 * dt)
	if b.ghost > b.hp: b.ghost = maxf(b.hp, b.ghost - 60 * dt)
	for n in b.dmgNum: n.t -= dt
	b.dmgNum = b.dmgNum.filter(func(n): return n.t > 0)
func bossWake(b, dur) -> void:
	if P.x > (GATE_COL + 3) * T and state == "play":
		b.st = "intro"; b.stT = dur; gateClosed = true; sfx.play("bell"); shake = 12
func bossContact(b, dmg) -> void:
	if overlap(pBox(), {"x": b.x + 12, "y": b.y + 10, "w": b.w - 24, "h": b.h - 14}): damagePlayer(dmg, b.x + b.w / 2)
func arenaX0() -> float: return (GATE_COL + 1) * T
func arenaX1() -> float: return (COLS - 1) * T
func floorY(x) -> float:
	for ty in range(3, ROWS):
		if solid(floori(x / T), ty): return ty * T
	return ROWS * T

func firePages(b, n, spread := 0.17, speed := 300.0) -> void:
	var bx = b.x + b.w / 2; var by = b.y + b.h / 2
	var a = atan2(P.y + P.h / 2 - by, P.x + P.w / 2 - bx)
	for i in range(n):
		var an = a + (i - (n - 1) / 2.0) * spread
		mkshot({"k": "page", "x": bx - 8, "y": by - 6, "w": 16.0, "h": 12.0, "vx": cos(an) * speed, "vy": sin(an) * speed, "dmg": 14, "rot": rnd(0, 6), "homeT": 0.6 if b.phase == 2 else 0.4, "sp": speed})
	sfx.play("arrow"); burst(bx, by, "#efe3c4", 10, 200, 0.5, {"g": 50.0})
func pageRing(b, n, off) -> void:
	var bx = b.x + b.w / 2; var by = b.y + b.h / 2
	for i in range(n):
		var an = off + i * TAU / n
		mkshot({"k": "page", "x": bx - 8, "y": by - 6, "w": 16.0, "h": 12.0, "vx": cos(an) * 230, "vy": sin(an) * 230, "dmg": 14, "rot": an})
	sfx.play("arrow")
func inkRain(b) -> void:
	var n = 10 if b.phase == 2 else 6
	var px = P.x + P.w / 2
	var xs = [px]
	var tries = 0
	while xs.size() < n and tries < 200:
		tries += 1
		var x = clampf(px + rnd(-460, 460), arenaX0() + 30, arenaX1() - 30)
		if xs.all(func(o): return absf(o - x) > 70): xs.append(x)
	for i in range(xs.size()):
		var x2 = xs[i]
		mkshot({"k": "drop", "x": x2 - 7, "y": 2 * T + 4, "w": 14.0, "h": 18.0, "g": 1200.0, "delay": 0.85 + i * 0.07, "dmg": 18, "gy": floorY(x2)})

func updateBook(b, dt) -> void:
	var gy = 15 * T
	if b.st == "dormant":
		b.ph += dt; b.y = 7 * T + sin(b.ph * 2) * 6; bossWake(b, 2.4); return
	if b.dead: return
	bossTick(b, dt)
	var m = 1.3 if b.phase == 2 else 1.0
	var bx = b.x + b.w / 2; var by = b.y + b.h / 2; var px = P.x + P.w / 2
	if b.phase == 1 and b.hp < b.maxHp / 2 and b.st in ["hover", "recover", "recoverAir"]:
		b.phase = 2; b.st = "roar"; b.stT = 1.6; sfx.play("bell")
	var flyTo = func(tx, ty, sp):
		b.vx = lerpf(b.vx, clampf((tx - bx) * 3, -sp, sp), minf(1.0, dt * 4)); b.vy = lerpf(b.vy, clampf((ty - by) * 3, -sp, sp), minf(1.0, dt * 4))
	b.dir = sgo(px - bx, b.dir)
	match b.st:
		"intro":
			flyTo.call(bx, gy - 230, 120)
			if b.stT <= 0: b.st = "hover"; b.stT = 1.0
		"hover":
			flyTo.call(px + b.side * 170, gy - 205 + sin(b.ph * 2) * 25, 260 * m)
			if b.stT <= 0: bookNext(b)
		"volley":
			flyTo.call(bx, by, 60)
			if b.stT <= 0:
				firePages(b, 7 if b.phase == 2 else 5, 0.17, 340.0 if b.phase == 2 else 300.0); b.cnt -= 1
				if b.cnt > 0: b.stT = 0.5
				else: b.st = "recoverAir"; b.stT = 0.8
		"swoopW":
			b.vx *= 0.9; b.vy = lerpf(b.vy, -90.0, minf(1.0, dt * 4))
			if randf() < 0.5: burst(bx + rnd(-50, 50), by, "#efe3c4", 1, 80, 0.4, {"g": 0.0})
			if b.stT <= 0:
				b.st = "swoop"; b.stT = 1.0
				var a = atan2(P.y + P.h / 2 - by, px - bx)
				b.vx = cos(a) * 560 * m; b.vy = maxf(120.0, sin(a) * 560 * m); sfx.play("heavy")
		"swoop":
			bossContact(b, 22)
			if b.y + b.h >= gy - 4 or b.stT <= 0:
				b.st = "recover"; b.stT = 1.3 / m; b.vx = 0.0; b.vy = 0.0; shake = 9; sfx.play("slam"); burst(bx, gy, "#6a5a48", 24, 260, 0.6, {"g": 300.0})
		"recover":
			b.vx *= 0.85; b.vy = 300.0
			if b.stT <= 0:
				b.st = "hover"; b.stT = rnd(0.9, 1.4) / m; b.side *= -1
		"rainW":
			flyTo.call(bx, 3.5 * T + b.h / 2, 320)
			if b.stT <= 0:
				inkRain(b); b.st = "recoverAir"; b.stT = 1.0
		"glyphW":
			flyTo.call(bx, 15 * T - 280, 160)
			if randf() < 0.6: burst(bx + rnd(-60, 60), by + rnd(-30, 30), "#b090ff", 1, 60, 0.6, {"add": true, "g": -40.0})
			if b.stT <= 0:
				glyphMines(b); flashT = 0.25; b.st = "recoverAir"; b.stT = 1.1
		"spiral":
			flyTo.call(bx, gy - 270, 200)
			if b.stT <= 0:
				pageRing(b, 12, b.ph); b.cnt -= 1
				if b.cnt > 0: b.stT = 0.55
				else: b.st = "recoverAir"; b.stT = 0.9
		"recoverAir":
			flyTo.call(bx, by, 80)
			if b.stT <= 0:
				b.st = "hover"; b.stT = rnd(0.7, 1.2) / m; b.side *= -1
		"roar":
			b.vx *= 0.9; b.vy *= 0.9; shake = maxf(shake, 5)
			if randf() < 0.6: burst(bx + rnd(-60, 60), by + rnd(-30, 30), "#ff7a3a", 1, 90, 1.0, {"add": true, "g": -100.0})
			if b.stT <= 0: b.st = "hover"; b.stT = 0.6
		"stagger":
			b.vx *= 0.9; b.vy = 260.0
			if b.stT <= 0: b.st = "hover"; b.stT = 0.6
	if b.phase == 2 and randf() < 0.25: burst(bx + rnd(-55, 55), by + rnd(-20, 20), "#ff8a3a", 1, 40, 0.8, {"add": true, "g": -80.0, "r": 2.0})
	b.x = clampf(b.x + b.vx * dt, arenaX0() + 20, arenaX1() - b.w - 20); b.y = clampf(b.y + b.vy * dt, 2.2 * T, gy - b.h)
func bookNext(b) -> void:
	var m = 0.8 if b.phase == 2 else 1.0
	var a = pickAttack(b, ["volley", "swoop", "rain", "glyphs", "spiral"] if b.phase == 2 else ["volley", "swoop", "rain", "glyphs"])
	if a == "spiral": b.st = "spiral"; b.stT = 0.8 * m; b.cnt = 2
	elif a == "volley": b.st = "volley"; b.stT = 0.75 * m; b.cnt = 3 if b.phase == 2 else 2
	elif a == "swoop": b.st = "swoopW"; b.stT = 0.65 * m
	elif a == "rain": b.st = "rainW"; b.stT = 0.8 * m
	else: b.st = "glyphW"; b.stT = 0.7 * m
func glyphMines(b) -> void:
	var n = 9 if b.phase == 2 else 6
	var px = P.x + P.w / 2; var gy = 15 * T
	var pts = []
	var tries = 0
	while pts.size() < n and tries < 300:
		tries += 1
		var x = clampf(px + rnd(-340, 340), arenaX0() + 40, arenaX1() - 40)
		var y = gy - rnd(40, 200)
		if pts.all(func(o): return Vector2(o.x - x, o.y - y).length() > 95): pts.append({"x": x, "y": y})
	for i in range(pts.size()):
		var q = pts[i]
		mkshot({"k": "glyph", "x": q.x - 36, "y": q.y - 36, "w": 72.0, "h": 72.0, "cx": q.x, "cy": q.y, "delay": 1.0 + i * 0.08, "life": 0.22, "dmg": 18, "seed": i})

func statueBeam(b, high) -> void:
	var gy = 15 * T; var bx = b.x + b.w / 2
	var y = gy - 90 if high else gy - 28
	var d = b.dir
	var x0 = bx if d > 0 else arenaX0()
	var x1 = arenaX1() if d > 0 else bx
	mkshot({"k": "beam", "x": x0, "y": y, "w": x1 - x0, "h": 18.0, "delay": 0.75 if b.phase == 2 else 0.95, "life": 0.45, "dmg": 24, "from": bx, "high": high, "dir": d})
func rockfall(b) -> void:
	var n = 10 if b.phase == 2 else 6
	var px = P.x + P.w / 2
	var xs = [px]
	var tries = 0
	while xs.size() < n and tries < 200:
		tries += 1
		var x = clampf(px + rnd(-520, 520), arenaX0() + 30, arenaX1() - 30)
		if xs.all(func(o): return absf(o - x) > 80): xs.append(x)
	for i in range(xs.size()):
		var x2 = xs[i]
		mkshot({"k": "rock", "x": x2 - 15, "y": 2 * T + 4, "w": 30.0, "h": 30.0, "g": 1300.0, "delay": 0.95 + i * 0.07, "dmg": 22, "gy": floorY(x2), "rot": rnd(0, 6)})
func stoneSpears(b, dir, n) -> void:
	var gy = 15 * T; var bx = b.x + b.w / 2
	for i in range(n):
		var x = bx + dir * (80 + i * 58)
		if x < arenaX0() + 10 or x > arenaX1() - 10: break
		mkshot({"k": "spike", "x": x - 16, "y": gy - 92, "w": 32.0, "h": 92.0, "gy": gy, "delay": 0.6 + i * 0.085, "life": 0.42, "dmg": 22, "seed": i + dir * 7})
func stoneShards(b) -> void:
	var n = 6 if b.phase == 2 else 5
	for i in range(n):
		mkshot({"k": "shard", "w": 14.0, "h": 14.0, "orbit": true, "ang": i * TAU / n, "delay": 1.1 + i * 0.22, "dmg": 16})
func statueNext(b) -> void:
	var m = 0.8 if b.phase == 2 else 1.0
	b.dir = sgo(P.x + P.w / 2 - b.x - b.w / 2, b.dir)
	var a = pickAttack(b, ["spears", "beam", "blink", "rocks", "shards"] if b.phase == 2 else ["spears", "beam", "blink", "rocks"])
	if a == "spears": b.st = "spearsW"; b.stT = 0.6 * m
	elif a == "beam":
		b.high = randf() < 0.5; statueBeam(b, b.high); b.st = "beamW"; b.stT = 0.75 if b.phase == 2 else 0.95; b.cnt = 1 if b.phase == 2 else 0
	elif a == "blink":
		b.st = "vanish"; b.stT = 0.3; b.after = "thrustW"; b.dest = clampf(P.x + P.w / 2 - P.face * 95, arenaX0() + 60, arenaX1() - 60)
	elif a == "rocks": b.st = "rocksW"; b.stT = 0.75 * m
	else: b.st = "shardsW"; b.stT = 0.5
func statueRelocate(b) -> void:
	var px = P.x + P.w / 2; var bx = b.x + b.w / 2
	var d = bx
	for k in range(20):
		d = rnd(arenaX0() + 80, arenaX1() - 80)
		if absf(d - px) > 220 and absf(d - bx) > 200: break
	b.st = "vanish"; b.stT = 0.45; b.after = "idle"; b.dest = d
func updateStatue(b, dt) -> void:
	var gy = 15 * T
	if b.st == "dormant":
		bossWake(b, 2.8); b.y = gy - b.h; return
	if b.dead: return
	bossTick(b, dt)
	var m = 1.3 if b.phase == 2 else 1.0
	var bx = b.x + b.w / 2; var px = P.x + P.w / 2
	b.y = gy - b.h - (4 + sin(b.ph * 2) * 4 if b.st == "idle" else 0)
	b.ghostly = (b.st in ["vanish", "hidden"] and (b.st == "hidden" or b.stT < 0.25)) or (b.st == "appear" and b.stT > 0.12)
	if b.phase == 1 and b.hp < b.maxHp / 2 and b.st in ["idle", "recover"]:
		b.phase = 2; b.st = "roar"; b.stT = 1.8; sfx.play("bell"); flashT = 0.6
	var done = func():
		if randf() < (0.8 if b.phase == 2 else 0.55): statueRelocate(b)
		else:
			b.st = "idle"; b.stT = rnd(0.5, 0.9) / m
	match b.st:
		"intro":
			shake = maxf(shake, 3)
			if randf() < 0.6: burst(bx + rnd(-40, 40), b.y + rnd(0, 30), "#8a8a86", 1, 60, 1.0, {"g": 300.0})
			if b.stT <= 0: b.st = "idle"; b.stT = 0.6
		"idle":
			b.dir = sgo(px - bx, b.dir); b.arm = lerpf(b.arm, 0.3, dt * 4)
			if b.stT <= 0: statueNext(b)
		"vanish":
			if randf() < 0.9: burst(bx + rnd(-40, 40), b.y + rnd(0, b.h), "#9a9a94", 2, 160, 0.7, {"g": -40.0})
			if b.stT <= 0:
				b.st = "hidden"; b.stT = 0.45 if b.after == "thrustW" else (0.4 if b.phase == 2 else 0.55); sfx.play("dash")
		"hidden":
			if b.stT <= 0:
				b.x = b.dest - b.w / 2; b.dir = sgo(px - b.dest, 1.0); b.st = "appear"; b.stT = 0.25; flashT = 0.2; sfx.play("heavy")
				burst(b.dest, gy - 60, "#dff4ff", 26, 300, 0.6, {"add": true, "g": 0.0})
		"appear":
			if b.stT <= 0:
				if b.after == "thrustW":
					b.st = "thrustW"; b.stT = 0.38 / (1.15 if b.phase == 2 else 1.0)
				else:
					b.st = "idle"; b.stT = 0.45 / m
		"spearsW":
			b.arm = lerpf(b.arm, -2.6, dt * 6)
			if b.stT <= 0:
				b.arm = 1.3; shake = 10; sfx.play("slam")
				var d = sgo(px - bx, b.dir)
				stoneSpears(b, d, 13 if b.phase == 2 else 10)
				if b.phase == 2: stoneSpears(b, -d, 6)
				b.st = "recover"; b.stT = 1.0 / m
		"beamW":
			b.arm = lerpf(b.arm, -0.2, dt * 4)
			if b.stT <= 0:
				b.st = "beamF"; b.stT = 0.5; shake = 6; flashT = 0.3; sfx.play("bell")
		"beamF":
			if b.stT <= 0:
				if b.cnt > 0:
					b.cnt -= 1; b.high = not b.high; statueBeam(b, b.high); b.st = "beamW"; b.stT = 0.75
				else:
					b.st = "recover"; b.stT = 0.8 / m
		"thrustW":
			b.dir = sgo(px - bx, b.dir); b.arm = lerpf(b.arm, PI + 0.2, dt * 10)
			if b.stT <= 0:
				b.st = "thrust"; b.stT = 0.16; b.hitDone = false; sfx.play("heavy")
		"thrust":
			b.arm = 0.0
			var hb = {"x": bx, "y": gy - 74, "w": 190.0, "h": 62.0} if b.dir > 0 else {"x": bx - 190, "y": gy - 74, "w": 190.0, "h": 62.0}
			if not b.hitDone and overlap(hb, pBox()):
				b.hitDone = true; damagePlayer(26, bx)
			if b.stT <= 0:
				b.st = "recover"; b.stT = 0.85 / m; burst(bx + b.dir * 170, gy - 44, "#dff4ff", 12, 260, 0.4, {"add": true})
		"rocksW":
			b.arm = lerpf(b.arm, -2.8, dt * 6)
			if b.stT <= 0:
				b.arm = 1.4; shake = 14; sfx.play("slam"); flashT = 0.2; rockfall(b); b.st = "recover"; b.stT = 1.2 / m
		"shardsW":
			b.arm = lerpf(b.arm, -1.2, dt * 6)
			if b.stT <= 0:
				stoneShards(b); b.st = "recover"; b.stT = 2.4
		"recover":
			b.arm = lerpf(b.arm, 0.3, dt * 3)
			if b.stT <= 0: done.call()
		"roar":
			shake = maxf(shake, 6)
			if randf() < 0.8: burst(bx + rnd(-50, 50), b.y + rnd(0, b.h), "#ff9a4a", 1, 80, 1.2, {"add": true, "g": -150.0})
			if b.stT <= 0: statueRelocate(b)
		"stagger":
			if b.stT <= 0: b.st = "idle"; b.stT = 0.3
	b.vx = 0.0
func updateBoss(b, dt) -> void:
	if b.kind == "book": updateBook(b, dt)
	elif b.kind == "statue": updateStatue(b, dt)
	else: updateMorgrim(b, dt)

# ---------------- leaderboard ----------------
func lbSort(a, b) -> bool:
	if a.time != b.time: return a.time < b.time
	return a.deaths < b.deaths
func loadSave() -> void:
	board = []
	if FileAccess.file_exists("user://tintling.json"):
		var f = FileAccess.open("user://tintling.json", FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			best = float(d.get("best", 0.0))
			board = d.get("board", [])
func writeSave() -> void:
	var f = FileAccess.open("user://tintling.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"best": best, "board": board}))
func addScore(entry) -> int:
	board.append(entry); board.sort_custom(lbSort); board = board.slice(0, 100)
	writeSave()
	return board.find(entry)

# ---------------- update ----------------
func charCard(i) -> Dictionary:
	var w = 360.0; var h = 440.0; var gap = 60.0
	return {"x": VW / 2.0 + (-w - gap / 2 if i == 0 else gap / 2), "y": 140.0, "w": w, "h": h}

func update(rdt: float) -> void:
	stateT += rdt; idle += rdt
	mouseT += rdt
	if mouseT > 2.5: mouse.active = false
	if slowT > 0:
		slowT -= rdt
		if slowT <= 0: timeScale = 1.0
	var dt = rdt * timeScale
	for a in ash:
		a.y += a.s * rdt; a.x += sin((a.y + a.w * 50) / 60) * 10 * rdt - 6 * rdt
		if a.y > VH:
			a.y = -5.0; a.x = randf() * VW
		if a.x < -5: a.x = VW
	for p in parts:
		if p.home:
			var tx = P.x + P.w / 2; var ty = P.y + P.h / 2; var a = atan2(ty - p.y, tx - p.x)
			p.vx += cos(a) * 1600 * dt; p.vy += sin(a) * 1600 * dt; p.vx *= 0.94; p.vy *= 0.94
			if Vector2(tx - p.x, ty - p.y).length() < 14: p.l = 0.0
		else:
			p.vx *= 0.93; p.vy = p.vy * 0.93 + p.g * dt
		p.x += p.vx * dt; p.y += p.vy * dt; p.l -= dt * (0.4 if p.home else 1.0)
	parts = parts.filter(func(p): return p.l > 0)
	shake = maxf(0, shake - 45 * rdt); bannerT -= rdt; flashT = maxf(0, flashT - rdt * 2)
	for t in torches:
		if randf() < 0.25: parts.append({"x": t.x + rnd(-4, 4), "y": t.y - 20, "vx": rnd(-20, 20), "vy": rnd(-90, -40), "l": rnd(0.6, 1.4), "m": 1.4, "c": "#ff9a40", "r": rnd(1, 2), "g": -20.0, "add": true, "home": false})

	if state == "title":
		cam.x = 300 + sin(stateT * 0.08) * 250
		if stateT > 0.4:
			if hit(["ArrowLeft", "KeyA", "ArrowUp", "KeyW"]) and titleSel != 0: titleSel = 0; sfx.play("pick")
			if hit(["ArrowRight", "KeyD", "ArrowDown", "KeyS"]) and titleSel != 1: titleSel = 1; sfx.play("pick")
			var go = hit(["Enter", "Space"])
			if hit(["Mouse0"]):
				for i in range(2):
					var r = titleBtn(i)
					if mouse.x > r.x and mouse.x < r.x + r.w and mouse.y > r.y and mouse.y < r.y + r.h:
						titleSel = i; go = true
			if go:
				duel_mode = titleSel == 1  # level mode (adventure) or the online duel arena
				nameInput = ""; state = "name"; stateT = 0.0; sfx.play("rest")
		return
	if state == "name":
		cam.x = 300 + sin(stateT * 0.08) * 250
		if idle > 60:
			state = "title"; stateT = 0.0
		return
	if state == "char":
		cam.x = 300 + sin(stateT * 0.08) * 250
		if idle > 60:
			state = "title"; stateT = 0.0; return
		if stateT < 0.2: return
		if hit(["ArrowLeft", "KeyA"]):
			charIdx = (charIdx + CHARS.size() - 1) % CHARS.size(); sfx.play("pick")
		if hit(["ArrowRight", "KeyD"]):
			charIdx = (charIdx + 1) % CHARS.size(); sfx.play("pick")
		if hit(["Escape"]):
			nameInput = playerName; state = "name"; stateT = 0.0; return
		var go = hit(["Enter", "Space"])
		if hit(["Mouse0"]):
			for i in range(CHARS.size()):
				var r = charCard(i)
				if mouse.x > r.x and mouse.x < r.x + r.w and mouse.y > r.y and mouse.y < r.y + r.h:
					if i == charIdx: go = true
					else:
						charIdx = i; sfx.play("pick")
		if go and duel_mode:
			duel.open_menu(); sfx.play("rest")
		elif go:
			newRun(); state = "play"; stateT = 0.0; sfx.play("rest")
		return
	if state.begins_with("duel"):
		duel.update(rdt, dt); return
	if state == "win":
		if (stateT > 1.5 and not pressed.is_empty()) or stateT > 40:
			state = "title"; stateT = 0.0
		return
	if state == "levelclear":
		if stateT > 2.8:
			if level == TUTORIAL: startChapterOne()
			else:
				loadLevel(level + 1); state = "play"; stateT = 0.0
		return
	if state == "play" or state == "dead":
		resetArm -= rdt
		if hit(["KeyR"]):
			if resetArm > 0:
				resetArm = 0.0; nameInput = playerName; state = "name"; stateT = 0.0; return
			resetArm = 2.5
	if state == "dead":
		if stateT > 3.6: respawn()
		return
	if idle > 90:
		state = "title"; stateT = 0.0; return
	if freeze > 0:
		freeze -= rdt; return
	if level == TUTORIAL and hit(["Enter"]):
		startChapterOne(); return
	time += rdt

	updatePlayer(dt)
	for e in enemies:
		if not e.dead:
			e.slow -= dt
			updateEnemy(e, dt * 0.45 if e.slow > 0 else slowedDt(e, dt))
	enemies = enemies.filter(func(e): return not e.dead)
	if not bossDead:
		boss.slow -= dt
		updateBoss(boss, dt * 0.65 if boss.slow > 0 else slowedDt(boss, dt))  # bosses shake it off better
	updateInk(dt)
	updateStrokes(dt)
	updateBlasts(dt)

	for s in shots:
		if s.k == "shard" and s.orbit:
			var b = boss
			s.ang += dt * 3.2; s.delay -= dt
			s.x = b.x + b.w / 2 + cos(s.ang) * 78 - 7; s.y = b.y + 50 + sin(s.ang) * 52 - 7
			if s.delay <= 0 or bossDead:
				s.orbit = false
				var a = atan2(P.y + P.h / 2 - s.y, P.x + P.w / 2 - s.x)
				s.vx = cos(a) * 520; s.vy = sin(a) * 520; sfx.play("arrow")
			continue
		if s.k == "ring":
			s.r += s.vr * dt; s.life -= dt
			if s.life <= 0:
				s.dead = true; continue
			var d = Vector2(P.x + P.w / 2 - s.cx, P.y + P.h / 2 - s.cy).length()
			if absf(d - s.r) < 16: damagePlayer(s.dmg, s.cx)
			continue
		if s.delay > 0:
			s.delay -= dt
			if s.delay <= 0 and s.k == "spike":
				sfx.play("heavy"); shake = maxf(shake, 4); burst(s.x + s.w / 2, s.gy, "#8a8a86", 8, 220, 0.4, {"g": 400.0})
			if s.delay <= 0 and s.k == "glyph":
				sfx.play("clang"); burst(s.cx, s.cy, "#c0a0ff", 16, 260, 0.4, {"add": true, "g": 0.0})
			continue
		if s.k == "spike" or s.k == "glyph":
			s.life -= dt
			if s.life <= 0: s.dead = true
			elif overlap(pBox(), s): damagePlayer(s.dmg, s.x + s.w / 2)
			continue
		if s.k == "page" and s.homeT > 0:
			s.homeT -= dt
			var a2 = atan2(P.y + P.h / 2 - s.y, P.x + P.w / 2 - s.x)
			var cur = atan2(s.vy, s.vx)
			var na = angLerp(cur, a2, minf(1.0, dt * 2.2))
			s.vx = cos(na) * s.sp; s.vy = sin(na) * s.sp
		if s.k == "beam":
			s.life -= dt
			if s.life <= 0: s.dead = true
			elif overlap(pBox(), s): damagePlayer(s.dmg, s.from)
			continue
		if s.g != 0: s.vy = minf(s.vy + s.g * dt, 950.0)
		if s.k == "page": s.rot += dt * 8
		s.x += s.vx * dt; s.y += s.vy * dt
		if s.k == "rock" or s.k == "drop":
			if s.y + s.h >= s.gy:
				s.dead = true; burst(s.x + s.w / 2, s.gy, "#8a8a86" if s.k == "rock" else "#1a1430", 16 if s.k == "rock" else 10, 220, 0.5, {"g": 400.0})
				if s.k == "rock":
					shake = maxf(shake, 5); sfx.play("heavy")
		elif s.k == "wave":
			s.life -= dt
			if randf() < 0.6: burst(s.x + s.w / 2, s.y + s.h, "#ffb070", 1, 80, 0.4, {"add": true, "g": -60.0})
			var fx = floori((s.x + s.w if s.vx > 0 else s.x) / T); var fy = floori((s.y + s.h / 2) / T)
			if s.life <= 0 or solid(fx, fy): s.dead = true
		elif solid(floori((s.x + s.w / 2) / T), floori((s.y + s.h / 2) / T)):
			s.dead = true; burst(s.x + s.w / 2, s.y, "#8a8070", 5, 120, 0.3)
		if not s.dead and overlap(pBox(), s):
			if damagePlayer(s.dmg, s.x + s.w / 2 - s.vx * 0.05 - (0.0 if s.vx != 0 else P.face * 10)): s.dead = s.k != "wave"
	shots = shots.filter(func(s): return not s.dead and s.x > -100 and s.x < COLS * T + 100)

	for b in pickups:
		b.ph += dt
		if overlap(b, P) and P.mana < maxCharges():  # a full knight leaves the star for later
			b.got = true; P.mana += 1; sfx.play("pick"); burst(b.x + 8, b.y + 8, "#9fd0ff", 8, 140, 0.4, {"add": true})
	pickups = pickups.filter(func(b): return not b.got)
	if level == TUTORIAL: updateTutorial()
	if bossDead and overlap(pBox(), exitDoor) and (level == TUTORIAL or level < 2):
		state = "levelclear"; stateT = 0.0; sfx.play("rest")
	elif bossDead and overlap(pBox(), exitDoor):
		state = "win"; stateT = 0.0; sfx.play("win")
		lastRank = addScore({"char": CH().id, "name": playerName if playerName != "" else "???", "time": roundf(time * 10) / 10.0, "deaths": deaths, "date": Time.get_unix_time_from_system()})
		if best == 0.0 or time < best:
			best = time; writeSave()
	var target = P.x + P.w / 2 - VW / 2.0 + P.face * 90
	cam.x += (target - cam.x) * minf(1.0, 4 * rdt)
	cam.x = clampf(cam.x, 0, COLS * T - VW)

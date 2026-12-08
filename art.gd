class_name TArt
extends TLogic
## Pre-rendered art: level tiles + parallax layers, baked once into SubViewport textures.

var THEMES := {
	"krypta": {"base": ["#4b5163", "#373c4b", "#272b37", "#1b1e27", "#121419"], "cap": ["#666c7e", "#8a90a0"], "books": false, "lib": false, "tint": null},
	"biblio": {"base": ["#5a4838", "#45362a", "#31261e", "#221a15", "#16110d"], "cap": ["#7d6650", "#a08568"], "books": true, "lib": true, "tint": Color(120 / 255.0, 60 / 255.0, 15 / 255.0, 0.14)},
	"glocke": {"base": ["#46525c", "#343e48", "#252d35", "#1a1f26", "#111519"], "cap": ["#5f6b76", "#8a96a2"], "books": false, "lib": false, "tint": Color(30 / 255.0, 60 / 255.0, 90 / 255.0, 0.12)},
}
var CANDLES: Array = []
var WINDOWS: Array = []
var font: Font
var font_i: Font
var glow_rid: RID
var lvl_vp: SubViewport
var lvl_proxy: DrawProxy
var layer_vps := {}
var layer_tex := {}
var bake := 1.0  # pre-rendered art resolution relative to 720p
# new background: one wall that scrolls with the level; sky and moon show only through its windows
var wall_vp: SubViewport
var wall_proxy: DrawProxy
var wall_windows: Array = []  # window centres (world x)
var wall_deco: Array = []     # centres between windows: statue / banner / bookcase
const WIN_W := 156.0
const WIN_TOP := 132.0
const WIN_BOTTOM := 470.0

func new_cv(node: Node2D) -> Cv:
	var g = Cv.new(RID(), RID(), glow_rid, font, font_i)
	g.multi = false; g.cur = node.get_canvas_item()
	return g

func size_vp(vp: SubViewport, w: int, h: int) -> void:
	var k = minf(bake, 16000.0 / w)  # stay below the GPU texture size limit
	vp.size = Vector2i(ceili(w * k), ceili(h * k))
	vp.size_2d_override = Vector2i(w, h)
	vp.size_2d_override_stretch = true

func make_vp(w: int, h: int, fn: Callable) -> SubViewport:
	var vp = SubViewport.new()
	size_vp(vp, w, h); vp.transparent_bg = true; vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	var pr = DrawProxy.new()
	pr.fn = fn
	vp.add_child(pr)
	add_child(vp)
	return vp

func setup_art() -> void:
	bake = clampf(DisplayServer.screen_get_size().y / float(VH), 1.0, 2.0)
	layer_vps["far"] = make_vp(BW, VH, func(n): _layer_far(new_cv(n)))
	layer_vps["mid"] = make_vp(BW, VH, func(n): _layer_mid(new_cv(n)))
	layer_vps["near"] = make_vp(BW, VH, func(n): _layer_near(new_cv(n)))
	layer_vps["lib"] = make_vp(BW, VH, func(n): _layer_lib(new_cv(n)))
	for k in layer_vps: layer_tex[k] = layer_vps[k].get_texture().get_rid()
	lvl_vp = SubViewport.new()
	lvl_vp.transparent_bg = true; lvl_vp.disable_3d = true
	lvl_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	lvl_proxy = DrawProxy.new()
	lvl_vp.add_child(lvl_proxy)
	add_child(lvl_vp)
	wall_vp = SubViewport.new()
	wall_vp.transparent_bg = true; wall_vp.disable_3d = true
	wall_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	wall_proxy = DrawProxy.new()
	wall_vp.add_child(wall_proxy)
	add_child(wall_vp)

func prerender_level(i) -> void:
	var th = THEMES[LEVELS[i].theme]
	size_vp(lvl_vp, int(COLS * T), int(ROWS * T))
	lvl_proxy.fn = func(n): _draw_level(new_cv(n), th)
	lvl_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	lvl_proxy.queue_redraw()
	_plan_wall()
	var key = LEVELS[i].theme
	size_vp(wall_vp, int(COLS * T), VH)
	wall_proxy.fn = func(n): _draw_wall(new_cv(n), key)
	wall_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	wall_proxy.queue_redraw()

func shade(hex: String, k: float) -> Color:
	var c = Color(hex)
	return Color(clampf(c.r + k / 255.0, 0, 1), clampf(c.g + k / 255.0, 0, 1), clampf(c.b + k / 255.0, 0, 1))

func depth(x, y) -> int:
	for d in range(1, 5):
		for dy in range(-d, d + 1):
			var dx = d - absi(dy)
			if rawTile(x + dx, y + dy) != "#" or rawTile(x - dx, y + dy) != "#": return d
	return 5

func _draw_level(g: Cv, th: Dictionary) -> void:
	CANDLES = []
	var BASE = th.base
	for y in range(ROWS):
		for x in range(COLS):
			var t = map[y][x]; var sx = x * T; var sy = y * T; var h = hsh(x, y)
			if t == "#":
				var d = depth(x, y)
				var base = BASE[d - 1]
				g.fillStyle = base; g.fillRect(sx, sy, T, T)
				if d <= 3:
					for r in range(2):
						var by = sy + r * 20
						var off = r * 20
						var segs = [[0, 40]] if off == 0 else [[0, 20], [20, 40]]
						for i in range(segs.size()):
							var a = segs[i][0]; var b = segs[i][1]
							var k = (hsh(x * 3 + i, y * 5 + r) - 0.5) * 22 - (d - 1) * 4
							g.fillStyle = shade(base, k); g.fillRect(sx + a + 1, by + 1, b - a - 2, 18)
							g.fillStyle = rgba(255, 255, 255, 0.05); g.fillRect(sx + a + 1, by + 1, b - a - 2, 2)
							g.fillStyle = rgba(0, 0, 0, 0.25); g.fillRect(sx + a + 1, by + 16, b - a - 2, 3)
							if hsh(x + i * 11, y + r * 7) > 0.8:
								g.fillStyle = rgba(0, 0, 0, 0.18); g.beginPath(); g.ellipse(sx + a + (b - a) / 2.0, by + 10, 5, 3, 0, 0, 7); g.fill()
						g.fillStyle = rgba(0, 0, 0, 0.5); g.fillRect(sx, by, T, 1.5)
						if off != 0: g.fillRect(sx + off - 1, by, 2, 20)
						else: g.fillRect(sx, by, 1.5, 20)
					if h > 0.86:
						g.strokeStyle = rgba(0, 0, 0, 0.55); g.lineWidth = 1.5; g.beginPath()
						var cx = sx + 8 + h * 20; var cy = sy + 4
						g.moveTo(cx, cy)
						for i in range(4):
							cx += (hsh(x, y + i) - 0.5) * 14; cy += 8; g.lineTo(cx, cy)
						g.stroke()
				else:
					for i in range(3):
						g.fillStyle = rgba(0, 0, 0, 0.15); g.fillRect(sx + hsh(x + i, y) * 36, sy + hsh(y, x + i) * 36, 4, 4)
				if rawTile(x, y - 1) != "#":
					g.fillStyle = th.cap[0]; g.fillRect(sx, sy, T, 7)
					g.fillStyle = th.cap[1]; g.fillRect(sx, sy, T, 2)
					g.fillStyle = rgba(0, 0, 0, 0.4); g.fillRect(sx, sy + 7, T, 3)
					if h < 0.3:
						g.fillStyle = rgba(0, 0, 0, 0.45); g.fillRect(sx + 10 + h * 40, sy, 6, 4)
					for i in range(6):
						var q = hsh(x * 7 + i, y * 3)
						if q > 0.45:
							var mx = sx + i * 7 + q * 3
							g.fillStyle = "#3c4636" if i % 2 == 1 else "#55603f"
							g.beginPath(); g.ellipse(mx, sy + 3, 5, 3, 0, 0, 7); g.fill()
							if q > 0.7: g.fillRect(mx - 1, sy + 3, 2, 6 + q * 8)
							g.strokeStyle = "#6c7752"; g.lineWidth = 1; g.beginPath(); g.moveTo(mx, sy); g.lineTo(mx + (q - 0.7) * 6, sy - 4 - q * 6); g.stroke()
					var dq = hsh(x, y + 99)
					if dq > 0.9 and th.books:
						var cols = ["#5a1e18", "#1e3a24", "#2a2448", "#6a4a18", "#1a3040"]
						var by2 = sy
						for i in range(2 + floori(h * 3)):
							var bw = 18 + hsh(x + i, y) * 10; var bh = 4 + hsh(i, x) * 2; var bxx = sx + 6 + (hsh(y, x + i) - 0.5) * 6
							g.fillStyle = cols[floori(hsh(x, y + i) * 5)]; g.fillRect(bxx, by2 - bh, bw, bh)
							g.fillStyle = rgba(220, 190, 120, 0.35); g.fillRect(bxx + 2, by2 - bh + 1, bw - 4, 1); by2 -= bh
					elif dq > 0.94:
						var kx = sx + 12 + h * 14
						g.fillStyle = "#cfc6b0"; g.beginPath(); g.ellipse(kx, sy - 6, 7, 6, 0, 0, 7); g.fill(); g.fillRect(kx - 4, sy - 3, 8, 3)
						g.fillStyle = "#1a1612"; g.beginPath(); g.arc(kx - 2.5, sy - 7, 1.8, 0, 7); g.fill(); g.beginPath(); g.arc(kx + 2.5, sy - 7, 1.8, 0, 7); g.fill()
					elif dq > 0.86 and CANDLES.size() < 40:
						var n = 1 + floori(hsh(y, x + 5) * 3)
						for i in range(n):
							var kx2 = sx + 8 + i * 9 + h * 6; var kh = 8 + hsh(x + i, y) * 12
							g.fillStyle = "#4a3a2a"; g.fillRect(kx2 - 3, sy - 2, 6, 2)
							g.fillStyle = "#d9cfb3"; g.fillRect(kx2 - 2, sy - kh, 4, kh)
							g.fillStyle = "#efe7d0"; g.fillRect(kx2 - 2, sy - kh, 1.5, kh)
							g.fillStyle = "#e9dfc4"; g.beginPath(); g.ellipse(kx2 + 2, sy - kh + 3, 1.6, 3, 0, 0, 7); g.fill()
							CANDLES.append({"x": kx2, "y": sy - kh, "ph": rnd(0, 6)})
					elif dq > 0.7:
						g.fillStyle = "#4a5060"; g.beginPath(); g.ellipse(sx + h * 30 + 5, sy - 2, 5, 3, 0, 0, 7); g.fill(); g.beginPath(); g.ellipse(sx + h * 30 + 12, sy - 1.5, 3, 2, 0, 0, 7); g.fill()
				if rawTile(x, y + 1) != "#":
					g.fillStyle = rgba(0, 0, 0, 0.45); g.fillRect(sx, sy + T - 5, T, 5)
					var q2 = hsh(x, y + 5)
					if q2 > 0.78:
						var ln = 3 + floori(hsh(y, x) * 6)
						g.strokeStyle = "#3d424e"; g.lineWidth = 2.5
						for i in range(ln):
							g.beginPath()
							if i % 2 == 1: g.ellipse(sx + 20, sy + T + 6 + i * 11, 2, 6, 0, 0, 7)
							else: g.ellipse(sx + 20, sy + T + 6 + i * 11, 5, 6, 0, 0, 7)
							g.stroke()
						if q2 > 0.93:
							g.fillStyle = "#3d424e"; g.beginPath(); g.moveTo(sx + 12, sy + T + ln * 11 + 4); g.lineTo(sx + 28, sy + T + ln * 11 + 4); g.lineTo(sx + 20, sy + T + ln * 11 + 20); g.fill()
					elif q2 > 0.55:
						g.strokeStyle = "#2e261f"; g.lineWidth = 2; g.beginPath()
						g.moveTo(sx + q2 * 30, sy + T); g.quadraticCurveTo(sx + q2 * 30 + 8, sy + T + 20, sx + q2 * 30 - 4, sy + T + 30 + q2 * 30); g.stroke()
					elif q2 > 0.35:
						g.fillStyle = BASE[0]; g.beginPath(); g.moveTo(sx + 8, sy + T); g.lineTo(sx + 16, sy + T + 10 + q2 * 20); g.lineTo(sx + 22, sy + T); g.fill()
				if rawTile(x - 1, y) != "#":
					g.fillStyle = rgba(255, 255, 255, 0.06); g.fillRect(sx, sy, 3, T)
				if rawTile(x + 1, y) != "#":
					g.fillStyle = rgba(0, 0, 0, 0.35); g.fillRect(sx + T - 4, sy, 4, T)
			elif t == "^":
				g.fillStyle = "#1b1d22"; g.fillRect(sx, sy + T - 8, T, 8)
				for i in range(4):
					var bx = sx + i * 10; var hgt = 22 + hsh(x + i, y) * 10
					var gr = g.createLinearGradient(bx, 0, bx + 10, 0)
					gr.addColorStop(0, "#5a606c"); gr.addColorStop(0.5, "#b8bfca"); gr.addColorStop(1, "#3a3f49")
					g.fillStyle = gr; g.beginPath(); g.moveTo(bx + 1, sy + T - 6); g.lineTo(bx + 5, sy + T - 6 - hgt); g.lineTo(bx + 9, sy + T - 6); g.fill()
					if hsh(i, x) > 0.5:
						g.fillStyle = "#6a3a22"; g.fillRect(bx + 3, sy + T - 14, 3, 5)

func _layer_far(g: Cv) -> void:
	var x = 0.0
	while x < BW:
		var w = 50 + hsh(x, 2) * 110; var h = 160 + hsh(x, 3) * 260; var top = 640 - h
		g.fillStyle = "#0e111b"; g.fillRect(x, top, w, h + 80)
		if hsh(x, 4) > 0.4:
			g.beginPath(); g.moveTo(x - 4, top); g.lineTo(x + w / 2, top - 60 - hsh(x, 5) * 120); g.lineTo(x + w + 4, top); g.fill()
		if hsh(x, 9) > 0.6:
			g.fillRect(x + w / 2 - 3, top - 200, 6, 140)
			g.beginPath(); g.moveTo(x + w / 2 - 10, top - 190); g.lineTo(x + w / 2, top - 260); g.lineTo(x + w / 2 + 10, top - 190); g.fill()
		for i in range(6):
			if hsh(x + i, 6) > 0.6:
				g.fillStyle = rgba(214, 140, 60, 0.25 + hsh(i, x) * 0.4); g.fillRect(x + 8 + hsh(x, i) * (w - 16), top + 20 + hsh(i, x + 3) * (h - 40), 3, 6)
		x += 40 + hsh(x, 1) * 120
	var fog = g.createLinearGradient(0, 420, 0, VH)
	fog.addColorStop(0, rgba(30, 34, 50, 0)); fog.addColorStop(1, rgba(30, 34, 50, 0.85))
	g.fillStyle = fog; g.fillRect(0, 420, BW, 300)

func _layer_mid(g: Cv) -> void:
	WINDOWS = []
	var x = 0
	while x < BW:
		var px = x + 150
		g.fillStyle = "#141824"; g.fillRect(px, 70, 64, VH)
		g.fillStyle = "#1c2130"; g.fillRect(px, 70, 8, VH); g.fillRect(px - 10, 70, 84, 18); g.fillRect(px - 6, 88, 76, 8)
		g.fillStyle = "#10131c"; g.fillRect(px + 56, 70, 8, VH)
		var yy = 110
		while yy < VH:
			g.fillStyle = rgba(0, 0, 0, 0.25); g.fillRect(px, yy, 64, 2); yy += 46
		g.strokeStyle = "#151a26"; g.lineWidth = 26; g.beginPath(); g.arc(px + 232, 90, 168, PI, 0); g.stroke()
		var wx = px + 182; var wy = 160; var ww = 100; var wh = 250
		g.fillStyle = "#1c2436"; g.beginPath(); g.moveTo(wx, wy + wh); g.lineTo(wx, wy + 50); g.quadraticCurveTo(wx, wy, wx + ww / 2.0, wy - 20); g.quadraticCurveTo(wx + ww, wy, wx + ww, wy + 50); g.lineTo(wx + ww, wy + wh); g.fill()
		var wg = g.createLinearGradient(0, wy, 0, wy + wh); wg.addColorStop(0, "#40506e"); wg.addColorStop(1, "#253048")
		g.fillStyle = wg; g.beginPath(); g.moveTo(wx + 10, wy + wh - 10); g.lineTo(wx + 10, wy + 54); g.quadraticCurveTo(wx + 10, wy + 10, wx + ww / 2.0, wy - 6); g.quadraticCurveTo(wx + ww - 10, wy + 10, wx + ww - 10, wy + 54); g.lineTo(wx + ww - 10, wy + wh - 10); g.fill()
		g.strokeStyle = "#141824"; g.lineWidth = 5; g.beginPath(); g.moveTo(wx + ww / 2.0, wy - 4); g.lineTo(wx + ww / 2.0, wy + wh - 10); g.stroke()
		g.beginPath(); g.moveTo(wx + 10, wy + 110); g.lineTo(wx + ww - 10, wy + 110); g.stroke()
		g.beginPath(); g.moveTo(wx + 10, wy + 180); g.lineTo(wx + ww - 10, wy + 180); g.stroke()
		g.beginPath(); g.arc(wx + ww / 2.0, wy + 50, 22, 0, 7); g.stroke()
		if hsh(x, 1) > 0.5:
			g.fillStyle = "#0d1018"; g.beginPath(); g.moveTo(wx + 40, wy + 120); g.lineTo(wx + 90, wy + 150); g.lineTo(wx + 60, wy + 200); g.fill()
		WINDOWS.append({"x": wx + 10, "y": wy + 40, "w": ww - 20, "h": wh - 50})
		x += 400

func _layer_near(g: Cv) -> void:
	var x = 0
	while x < BW:
		var sx = x + 80 + hsh(x, 1) * 120
		g.fillStyle = "#0b0d14"
		g.fillRect(sx - 40, 560, 80, 160); g.fillRect(sx - 50, 548, 100, 16)
		g.beginPath(); g.moveTo(sx - 30, 548); g.quadraticCurveTo(sx - 40, 430, sx - 18, 380); g.quadraticCurveTo(sx, 340, sx + 18, 380); g.quadraticCurveTo(sx + 40, 430, sx + 30, 548); g.fill()
		g.beginPath(); g.ellipse(sx, 372, 20, 26, 0, 0, 7); g.fill()
		g.fillStyle = "#151924"; g.beginPath(); g.ellipse(sx + 3, 378, 9, 12, 0, 0, 7); g.fill()
		g.fillStyle = "#0b0d14"; g.fillRect(sx - 3, 420, 6, 140); g.fillRect(sx - 18, 430, 36, 6)
		var bx = x + 360 + hsh(x, 2) * 80; var bl = 220 + hsh(x, 3) * 120
		g.fillStyle = "#2b1216"; g.beginPath(); g.moveTo(bx, 40); g.lineTo(bx + 60, 40)
		for i in range(7): g.lineTo(bx + 60 - i * 10, 40 + bl - (i % 2) * 26 - hsh(i, x) * 20)
		g.closePath(); g.fill()
		g.fillStyle = "#5a4520"; g.fillRect(bx - 4, 36, 68, 6)
		g.strokeStyle = "#4a3a1e"; g.lineWidth = 2; g.beginPath(); g.arc(bx + 30, 100, 14, 0, 7); g.stroke()
		x += 600

func _layer_lib(g: Cv) -> void:
	var cols = ["#3a1a14", "#1e2a1a", "#2a2238", "#3a2c14", "#14222e"]
	var x = 0
	while x < BW:
		var sx = x + 40 + hsh(x, 1) * 60; var w = 200; var top = 110 + hsh(x, 2) * 80
		g.fillStyle = "#120d0a"; g.fillRect(sx, top, w, VH - top)
		g.fillStyle = "#1e160f"; g.fillRect(sx - 8, top - 14, w + 16, 16); g.fillRect(sx - 4, top, 6, VH - top); g.fillRect(sx + w - 2, top, 6, VH - top)
		var yy = top + 10
		while yy < VH - 40:
			g.fillStyle = "#0b0806"; g.fillRect(sx + 4, yy + 38, w - 8, 6)
			var bx = sx + 8
			while bx < sx + w - 16:
				var bw = 6 + hsh(bx, yy) * 8; var bh = 24 + hsh(yy, bx) * 12
				g.fillStyle = cols[floori(hsh(bx, yy + 3) * 5)]; g.fillRect(bx, yy + 38 - bh, bw, bh)
				g.fillStyle = rgba(200, 170, 90, 0.14); g.fillRect(bx, yy + 38 - bh + 4, bw, 1.5); g.fillRect(bx, yy + 34, bw, 1)
				bx += bw + 1 + (12 if hsh(bx, 1) > 0.88 else 0)
			yy += 46
		if hsh(x, 5) > 0.45:
			g.strokeStyle = "#1e160f"; g.lineWidth = 4
			var l = sx + w - 50
			g.beginPath(); g.moveTo(l, top); g.lineTo(l + 30, VH); g.stroke()
			g.beginPath(); g.moveTo(l + 26, top); g.lineTo(l + 56, VH); g.stroke()
			for k in range(1, 14):
				var q = k / 14.0
				g.beginPath(); g.moveTo(l + 30 * q, top + (VH - top) * q); g.lineTo(l + 26 + 30 * q, top + (VH - top) * q); g.stroke()
		x += 340

# ===================================================================== new background wall
func torch_xs() -> Array:
	var out = []
	for e in ENTS:
		if e.t == "t": out.append(e.x * T + T / 2)
	return out

# windows go where no torch hangs, so every torch has stone behind it
func _plan_wall() -> void:
	wall_windows = []; wall_deco = []
	var torch = torch_xs()
	var x = 300.0
	var width = COLS * T
	while x < width - 220:
		if torch.all(func(t): return absf(t - x) > WIN_W / 2 + 50):
			wall_windows.append(x); x += 520.0
		else:
			x += 60.0
	for i in range(wall_windows.size() - 1):
		var mid = (wall_windows[i] + wall_windows[i + 1]) / 2.0
		if torch.all(func(t): return absf(t - mid) > 90): wall_deco.append(mid)

func _arch(x: float) -> Array:  # pointed arch, left foot to right foot
	var pts = []
	var hw = WIN_W / 2; var spring = WIN_TOP + 96
	for i in range(11):
		var t = i / 10.0
		pts.append(Vector2(x - hw, spring).lerp(Vector2(x - hw, WIN_TOP + 22), t).lerp(Vector2(x - hw, WIN_TOP + 22).lerp(Vector2(x, WIN_TOP), t), t))
	for i in range(1, 11):
		var t = i / 10.0
		pts.append(Vector2(x, WIN_TOP).lerp(Vector2(x + hw, WIN_TOP + 22), t).lerp(Vector2(x + hw, WIN_TOP + 22).lerp(Vector2(x + hw, spring), t), t))
	return pts

func _draw_wall(g: Cv, key: String) -> void:
	var C = {"krypta": ["#1b2030", "#222839", "#2c3347", "#3a4259"], "biblio": ["#1d1510", "#251b13", "#332519", "#4a3622"],
		"glocke": ["#1a222a", "#212c35", "#2c3944", "#3b4a57"]}[key]
	var width = COLS * T
	# solid wall, leaving the window openings free
	var from = 0.0
	for wx in wall_windows:
		var l = wx - WIN_W / 2; var r = wx + WIN_W / 2
		g.fillStyle = C[0]; g.fillRect(from, 0, l - from, VH)
		g.fillRect(l, 0, WIN_W, WIN_TOP); g.fillRect(l, WIN_BOTTOM, WIN_W, VH - WIN_BOTTOM)
		var arch = _arch(wx)
		for side in [0, 1]:  # the stone between arch and the square above it
			g.beginPath(); g.moveTo(l if side == 0 else r, WIN_TOP)
			var part = arch.slice(0, 11) if side == 0 else arch.slice(10, 21)
			if side == 1: part.reverse()
			g.lineTo(wx, WIN_TOP)
			part.reverse()
			for p in part: g.lineTo(p.x, p.y)
			g.closePath(); g.fill()
		from = r
	g.fillStyle = C[0]; g.fillRect(from, 0, width - from, VH)
	# stone blocks (skipped around windows)
	var row = 0
	var y = 84.0
	while y < 640:
		var x = -float(row % 2) * 44.0
		while x < width:
			var free = true
			for wx in wall_windows:
				if x + 86 > wx - WIN_W / 2 - 14 and x < wx + WIN_W / 2 + 14 and y + 34 > WIN_TOP - 14 and y < WIN_BOTTOM + 18:
					free = false; break
			if free:
				var h = hsh(x + 977, row)
				if h > 0.35:
					g.fillStyle = C[1]; g.fillRect(x + 2, y + 2, 84, 31)
					g.fillStyle = rgba(255, 255, 255, 0.025); g.fillRect(x + 2, y + 2, 84, 2)
				g.fillStyle = rgba(0, 0, 0, 0.28); g.fillRect(x + 2, y + 32, 84, 2); g.fillRect(x + 86, y + 2, 2, 32)
			x += 88.0
		y += 35.0; row += 1
	# window frames, glass bars and sills
	for wx in wall_windows:
		var arch = _arch(wx)
		g.strokeStyle = C[2]; g.lineWidth = 14; g.beginPath(); g.moveTo(wx - WIN_W / 2, WIN_BOTTOM)
		for p in arch: g.lineTo(p.x, p.y)
		g.lineTo(wx + WIN_W / 2, WIN_BOTTOM); g.stroke()
		g.strokeStyle = C[3]; g.lineWidth = 2; g.beginPath(); g.moveTo(wx - WIN_W / 2 + 7, WIN_BOTTOM)
		for p in arch: g.lineTo(wx + (p.x - wx) * 0.91, p.y + 7)
		g.lineTo(wx + WIN_W / 2 - 7, WIN_BOTTOM); g.stroke()
		g.fillStyle = C[2]; g.fillRect(wx - 3, WIN_TOP + 4, 6, WIN_BOTTOM - WIN_TOP - 4)
		g.fillRect(wx - WIN_W / 2, WIN_TOP + 128, WIN_W, 5); g.fillRect(wx - WIN_W / 2, WIN_TOP + 230, WIN_W, 5)
		g.strokeStyle = C[2]; g.lineWidth = 5; g.beginPath(); g.arc(wx, WIN_TOP + 74, 24, 0, 7); g.stroke()
		g.fillStyle = C[2]; g.fillRect(wx - WIN_W / 2 - 16, WIN_BOTTOM, WIN_W + 32, 14)
		g.fillStyle = C[3]; g.fillRect(wx - WIN_W / 2 - 16, WIN_BOTTOM, WIN_W + 32, 3)
	# decoration between the windows
	for i in range(wall_deco.size()):
		var dx = wall_deco[i]
		if key == "biblio": _wall_bookcase(g, dx)
		elif i % 2 == 0: _wall_niche(g, dx, C)
		else: _wall_banner(g, dx)
	# stone columns that carry the torches
	for tx in torch_xs():
		g.fillStyle = rgba(0, 0, 0, 0.3); g.fillRect(tx + 28, 96, 10, 540)
		g.fillStyle = C[2]; g.fillRect(tx - 28, 96, 56, 540)
		g.fillStyle = C[3]; g.fillRect(tx - 28, 96, 6, 540)
		g.fillStyle = rgba(0, 0, 0, 0.25); g.fillRect(tx + 16, 96, 12, 540)
		var yy = 130.0
		while yy < 620:
			g.fillStyle = rgba(0, 0, 0, 0.3); g.fillRect(tx - 28, yy, 56, 2); yy += 52
		g.fillStyle = C[3]; g.fillRect(tx - 38, 96, 76, 10); g.fillRect(tx - 34, 106, 68, 8)
		g.fillStyle = C[2]; g.fillRect(tx - 36, 566, 72, 70); g.fillStyle = C[3]; g.fillRect(tx - 36, 566, 72, 4)
	# cornice under the ceiling
	g.fillStyle = C[2]; g.fillRect(0, 80, width, 16)
	g.fillStyle = C[3]; g.fillRect(0, 93, width, 3)
	var shadow = g.createLinearGradient(0, 96, 0, 170); shadow.addColorStop(0, rgba(0, 0, 0, 0.45)); shadow.addColorStop(1, rgba(0, 0, 0, 0))
	g.fillStyle = shadow; g.fillRect(0, 96, width, 74)

func _wall_niche(g: Cv, x: float, C: Array) -> void:  # a hooded statue in an alcove
	g.fillStyle = "#0e111b"; g.beginPath(); g.moveTo(x - 46, 560); g.lineTo(x - 46, 330); g.quadraticCurveTo(x - 40, 276, x, 262); g.quadraticCurveTo(x + 40, 276, x + 46, 330); g.lineTo(x + 46, 560); g.closePath(); g.fill()
	g.strokeStyle = C[2]; g.lineWidth = 7; g.stroke()
	g.fillStyle = C[1]; g.fillRect(x - 30, 520, 60, 40); g.fillStyle = C[2]; g.fillRect(x - 36, 512, 72, 10)
	g.fillStyle = C[2]; g.beginPath(); g.moveTo(x - 24, 512); g.quadraticCurveTo(x - 30, 420, x - 14, 382); g.quadraticCurveTo(x, 350, x + 14, 382); g.quadraticCurveTo(x + 30, 420, x + 24, 512); g.closePath(); g.fill()
	g.fillStyle = "#0a0c13"; g.beginPath(); g.ellipse(x, 390, 8, 11, 0, 0, 7); g.fill()
	g.fillStyle = C[3]; g.fillRect(x - 2.5, 420, 5, 92); g.fillRect(x - 14, 430, 28, 5)

func _wall_banner(g: Cv, x: float) -> void:
	g.fillStyle = "#6a5326"; g.fillRect(x - 40, 128, 80, 7)
	g.fillStyle = "#38161b"; g.beginPath(); g.moveTo(x - 32, 135); g.lineTo(x + 32, 135)
	for i in range(7): g.lineTo(x + 32 - i * 64.0 / 6.0, 400 - (i % 2) * 30)
	g.closePath(); g.fill()
	g.fillStyle = rgba(0, 0, 0, 0.25); g.fillRect(x - 14, 135, 8, 236); g.fillRect(x + 12, 135, 6, 236)
	g.strokeStyle = "#7a6030"; g.lineWidth = 3; g.beginPath(); g.arc(x, 220, 17, 0, 7); g.stroke()
	g.beginPath(); g.moveTo(x, 196); g.lineTo(x, 250); g.stroke()

func _wall_bookcase(g: Cv, x: float) -> void:
	var cols = ["#3a1a14", "#1e2a1a", "#2a2238", "#3a2c14", "#14222e"]
	var w = 190.0; var l = x - w / 2; var top = 150.0
	g.fillStyle = "#100b08"; g.fillRect(l, top, w, 600 - top)
	g.fillStyle = "#35261a"; g.fillRect(l - 9, top - 14, w + 18, 16); g.fillRect(l - 5, top, 7, 600 - top); g.fillRect(l + w - 2, top, 7, 600 - top)
	var yy = top + 10
	while yy < 560:
		g.fillStyle = "#2a1d12"; g.fillRect(l + 2, yy + 38, w - 4, 6)
		var bx = l + 8
		while bx < l + w - 18:
			var bw = 6 + hsh(bx, yy) * 8; var bh = 24 + hsh(yy, bx) * 12
			g.fillStyle = cols[floori(hsh(bx, yy + 3) * 5)]; g.fillRect(bx, yy + 38 - bh, bw, bh)
			g.fillStyle = rgba(200, 170, 90, 0.16); g.fillRect(bx, yy + 42 - bh, bw, 1.5)
			bx += bw + 1 + (12 if hsh(bx, 1) > 0.88 else 0)
		yy += 46

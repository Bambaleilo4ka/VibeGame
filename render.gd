class_name TRender
extends TArt
## All drawing (world, characters, bosses, HUD, menus) through the Cv canvas shim.

const LIGHT_SHADER := """
shader_type canvas_item;
uniform vec4 lights[160];
uniform int n = 0;
varying vec2 wp;
void vertex() { wp = VERTEX; }
void fragment() {
	float rem = 1.0;
	for (int i = 0; i < 160; i++) {
		if (i >= n) break;
		vec4 L = lights[i];
		float d = distance(wp, L.xy) / L.z;
		if (d < 1.0) {
			float a = d < 0.5 ? mix(1.0, 0.55, d / 0.5) : mix(0.55, 0.0, (d - 0.5) / 0.5);
			rem *= 1.0 - L.w * a;
		}
	}
	COLOR = vec4(4.0 / 255.0, 5.0 / 255.0, 12.0 / 255.0, 0.6 * rem);
}
"""
const INK := "#2a1d12"
const RED_INK := "#7a1f12"

var classic := false  # F2: show the original sprites
var old_bg := false   # F3: show the original background
var cvW: Cv
var cvU: Cv
var world_root: RID
var ui_root: RID
var add_material: CanvasItemMaterial
var light_material: ShaderMaterial
var glow_texture: GradientTexture2D
var vig_tex: ImageTexture
var grain_tex: ImageTexture
var EYES: Array = []
var ctx: Cv
var dbg := ""

func setup_render() -> void:
	var sf = SystemFont.new()
	sf.font_names = PackedStringArray(["Georgia", "DejaVu Serif", "Liberation Serif", "Noto Serif", "serif"])
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	var sfi = SystemFont.new()
	sfi.font_names = sf.font_names; sfi.font_italic = true
	font = sf; font_i = sfi
	var grad = Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1)); grad.set_color(1, Color(1, 1, 1, 0))
	glow_texture = GradientTexture2D.new()
	glow_texture.gradient = grad; glow_texture.width = 128; glow_texture.height = 128
	glow_texture.fill = GradientTexture2D.FILL_RADIAL
	glow_texture.fill_from = Vector2(0.5, 0.5); glow_texture.fill_to = Vector2(1.0, 0.5)
	glow_rid = glow_texture.get_rid()
	add_material = CanvasItemMaterial.new()
	add_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var sh = Shader.new(); sh.code = LIGHT_SHADER
	light_material = ShaderMaterial.new(); light_material.shader = sh
	# vignette (smooth, baked at 1/8 res)
	var vi = Image.create(160, 90, false, Image.FORMAT_RGBA8)
	for yy in range(90):
		for xx in range(160):
			var d = Vector2((xx + 0.5) * 8 - 640.0, (yy + 0.5) * 8 - VH / 2.0).length()
			var a = clampf((d - VH * 0.3) / (VH * 0.95 - VH * 0.3), 0, 1) * 0.7
			vi.set_pixel(xx, yy, Color(0, 0, 0, a))
	vig_tex = ImageTexture.create_from_image(vi)
	var gi = Image.create(256, 256, false, Image.FORMAT_L8)
	for yy in range(256):
		for xx in range(256):
			var v = randf()
			gi.set_pixel(xx, yy, Color(v, v, v))
	grain_tex = ImageTexture.create_from_image(gi)
	world_root = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(world_root, get_canvas_item())
	ui_root = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(ui_root, get_canvas_item())
	RenderingServer.canvas_item_set_z_index(ui_root, 4000)
	cvW = Cv.new(world_root, add_material.get_rid(), glow_rid, font, font_i)
	cvU = Cv.new(ui_root, add_material.get_rid(), glow_rid, font, font_i)
	setup_art()

# ===================================================================== school logo
# The crest lives in school_logo.svg (vector). It is rasterised at runtime with Godot's SVG renderer at the
# exact on-screen pixel size (re-done for each size / window scale), so it stays sharp everywhere.
# school_logo.svg.import uses the "keep" importer, so exported builds ship the .svg file as-is.
const LOGO_SVG := "res://school_logo.svg"
const LOGO_W := 919.0
const LOGO_H := 857.0
var logo_svg := ""
var logo_cache := {}

func screen_scale() -> float:
	var ws = DisplayServer.window_get_size()
	return maxf(0.25, minf(ws.x / float(VW), ws.y / float(VH)))

func logoTex(w: float) -> RID:
	var pw = maxi(8, roundi(w * screen_scale()))
	if not logo_cache.has(pw):
		if logo_svg == "": logo_svg = FileAccess.get_file_as_string(LOGO_SVG)
		var im = Image.new()
		if logo_svg == "" or im.load_svg_from_string(logo_svg, pw / LOGO_W) != OK: return RID()
		logo_cache[pw] = ImageTexture.create_from_image(im)
	return logo_cache[pw].get_rid()

# ===================================================================== helpers
func cc(col, fl):
	return "#f4efe6" if fl else col
func eye(x, y, r, c, dot = null) -> void:
	EYES.append({"x": x, "y": y, "r": r, "c": c, "dot": dot})
func fmt(s) -> String:
	return "%d:%02d" % [floori(s / 60.0), floori(fmod(s, 60.0))]
func txt(s, x, y, size, col, align := "center", spacing := 0.0, glowc = null) -> void:
	ctx.setfont(size); ctx.textAlign = align; ctx.spacing = spacing
	if glowc != null:
		for i in range(8):
			var a = i * TAU / 8.0
			ctx.fillStyle = Color(glowc.r, glowc.g, glowc.b, 0.11); ctx.fillText(s, x + cos(a) * 4, y + sin(a) * 4)
	ctx.fillStyle = rgba(0, 0, 0, 0.85); ctx.fillText(s, x + 2, y + 2)
	ctx.fillStyle = col; ctx.fillText(s, x, y)
	ctx.spacing = 0.0
func inkTxt(s, x, y, size, col = INK, align := "center", spacing := 0.0) -> void:
	ctx.setfont(size); ctx.textAlign = align; ctx.spacing = spacing
	ctx.fillStyle = col; ctx.fillText(s, x, y)
	ctx.spacing = 0.0
func rough(x, y, w, h, seed, amp := 3.0) -> void:
	var n = maxi(4, floori(w / 16)); var m = maxi(3, floori(h / 16))
	ctx.beginPath()
	for i in range(n + 1): ctx.lineTo(x + w * i / n, y + (hsh(seed, i) - 0.5) * amp * 2)
	for i in range(1, m + 1): ctx.lineTo(x + w + (hsh(seed + 1, i) - 0.5) * amp * 2, y + h * i / m)
	for i in range(n - 1, -1, -1): ctx.lineTo(x + w * i / n, y + h + (hsh(seed + 2, i) - 0.5) * amp * 2)
	for i in range(m - 1, 0, -1): ctx.lineTo(x + (hsh(seed + 3, i) - 0.5) * amp * 2, y + h * i / m)
	ctx.closePath()
var parch_cache := {}
func parchment(x, y, w, h, seed := 1, alpha := 0.96, flat := false) -> void:
	var key = "%d_%d_%d_%d_%d" % [int(w), int(h), seed, int(alpha * 100), int(flat)]
	if not parch_cache.has(key):
		var pw = int(w) + 48; var ph = int(h) + 48
		var vp = make_vp(pw, ph, func(n):
			var saved = ctx
			ctx = new_cv(n)
			_parchment_raw(24.0, 24.0, int(w), int(h), seed, 0.96, flat)
			ctx = saved)
		parch_cache[key] = vp
	var vp2: SubViewport = parch_cache[key]
	ctx.save(); ctx.globalAlpha *= alpha
	ctx.image(vp2.get_texture().get_rid(), Rect2(x - 24, y - 24, vp2.size_2d_override.x, vp2.size_2d_override.y))
	ctx.restore()
func _parchment_raw(x, y, w, h, seed := 1, alpha := 0.96, flat := false) -> void:
	ctx.save(); ctx.globalAlpha = 1.0
	for k in [] if flat else [[8, 0.10], [4, 0.14], [0, 0.26]]:
		ctx.save(); ctx.translate(0, 5); rough(x - k[0], y - k[0], w + k[0] * 2, h + k[0] * 2, seed, 3.5); ctx.fillStyle = rgba(0, 0, 0, k[1]); ctx.fill(); ctx.restore()
	rough(x, y, w, h, seed, 3.5)
	var g = ctx.createLinearGradient(x, y, x + w * 0.35, y + h); g.addColorStop(0, "#e6d8b4"); g.addColorStop(1, "#c4ab7d")
	ctx.fillStyle = g; ctx.fill()
	if flat:
		ctx.strokeStyle = "#8a7048"; ctx.lineWidth = 2; ctx.stroke()
	ctx.clip()
	var e = Color(90 / 255.0, 50 / 255.0, 15 / 255.0, 0.32)
	var z = Color(90 / 255.0, 50 / 255.0, 15 / 255.0, 0.0)
	var bw = minf(26.0, minf(w, h) * 0.4)
	for r in [] if flat else [[x - 10, y - 10, w + 20, bw + 10, 0], [x - 10, y + h - bw, w + 20, bw + 10, 1], [x - 10, y - 10, bw + 10, h + 20, 2], [x + w - bw, y - 10, bw + 10, h + 20, 3]]:
		var gg
		if r[4] == 0: gg = ctx.createLinearGradient(0, r[1], 0, r[1] + r[3])
		elif r[4] == 1: gg = ctx.createLinearGradient(0, r[1] + r[3], 0, r[1])
		elif r[4] == 2: gg = ctx.createLinearGradient(r[0], 0, r[0] + r[2], 0)
		else: gg = ctx.createLinearGradient(r[0] + r[2], 0, r[0], 0)
		gg.addColorStop(0, e); gg.addColorStop(1, z)
		ctx.fillStyle = gg; ctx.fillRect(r[0], r[1], r[2], r[3])
	for i in range(4):
		ctx.fillStyle = rgba(110, 70, 30, 0.08); ctx.beginPath(); ctx.ellipse(x + hsh(seed, i + 9) * w, y + hsh(i + 9, seed) * h, 10 + hsh(i, seed) * 24, 6 + hsh(seed, i) * 12, 0, 0, 7); ctx.fill()
	ctx.restore()
func prompt(x, y, t, flat := false) -> void:
	ctx.setfont(19); ctx.spacing = 1.0
	var w = ctx.measure(t) + 40; ctx.spacing = 0.0
	parchment(x - w / 2, y - 19, w, 38, int(w) % 97, 0.96, flat)  # seed from width: panels are cached
	inkTxt(t, x, y + 1, 19, INK, "center", 1)
func glowAt(x, y, r, c) -> void: ctx.glow(x, y, r, c)
func brass(x0, x1):
	var g = ctx.createLinearGradient(x0, 0, x1, 0); g.addColorStop(0, "#6a4a1a"); g.addColorStop(0.5, "#d9b05a"); g.addColorStop(1, "#5a3c14"); return g
func inkDrop(x, y, r) -> void:
	ctx.beginPath(); ctx.moveTo(x, y - r * 1.6); ctx.quadraticCurveTo(x + r, y - r * 0.2, x + r, y + r * 0.3); ctx.arc(x, y + r * 0.3, r, 0, PI)
	ctx.quadraticCurveTo(x - r, y - r * 0.2, x, y - r * 1.6); ctx.closePath()
func circ(x, y, r) -> void: ctx.dot(x, y, r)
func ell(x, y, rx, ry) -> void: ctx.fillEllipse(x, y, rx, ry)
func vial(x, y, full, s := 1.0) -> void:
	ctx.save(); ctx.translate(x, y); ctx.scale(s, s)
	ctx.beginPath(); ctx.moveTo(-4, -14); ctx.lineTo(4, -14); ctx.lineTo(4, -7); ctx.quadraticCurveTo(10, -4, 10, 4); ctx.arc(0, 4, 10, 0, PI); ctx.quadraticCurveTo(-10, -4, -4, -7); ctx.closePath()
	ctx.fillStyle = rgba(30, 26, 34, 0.85); ctx.fill()
	if full:
		ctx.save(); ctx.clip()
		var g = ctx.createLinearGradient(0, -4, 0, 14); g.addColorStop(0, "#ffb347"); g.addColorStop(1, "#c4561a")
		ctx.fillStyle = g; ctx.fillRect(-12, -2 + sin(stateT * 3 + x) * 1, 24, 18); ctx.restore()
	ctx.strokeStyle = rgba(230, 220, 200, 0.6); ctx.lineWidth = 1.5; ctx.stroke()
	ctx.fillStyle = "#8a6a3a"; ctx.fillRect(-5, -18, 10, 5)
	ctx.fillStyle = rgba(255, 255, 255, 0.35); ctx.fillRect(-6, -1, 2, 8)
	ctx.restore()
	if full: glowAt(x, y + 4 * s, 22 * s, rgba(255, 150, 60, 0.25))

# ===================================================================== backdrop
func drawLayer(key, par) -> void:
	var ox = -fposmod(cam.x * par, BW)
	var x = ox
	while x < VW:
		ctx.image(layer_tex[key], Rect2(x, 0, BW, VH)); x += BW
func drawSky() -> void:
	var g = ctx.createLinearGradient(0, 0, 0, VH)
	g.addColorStop(0, "#070912"); g.addColorStop(0.45, "#141a2a"); g.addColorStop(0.8, "#261e16"); g.addColorStop(1, "#18120d")
	ctx.fillStyle = g; ctx.fillRect(0, 0, VW, VH)
	var ex = VW * 0.72 - cam.x * 0.03; var ey = 150.0
	glowAt(ex, ey, 220, rgba(200, 150, 90, 0.12))
	ctx.fillStyle = "#050507"; circ(ex, ey, 62)
	for k in [[16.0, 0.06], [9.0, 0.10], [2.5, 0.75]]:
		ctx.strokeStyle = rgba(240, 200, 140, k[1]); ctx.lineWidth = k[0]; ctx.beginPath(); ctx.arc(ex, ey, 63, 0, 7); ctx.stroke()
# the wall scrolls with the level, so torches and banners stay put on it
func drawWall() -> void:
	for wx in wall_windows:  # a pale night sky behind each opening
		var x = wx - cam.x
		if x < -120 or x > VW + 120: continue
		var sky = ctx.createLinearGradient(0, WIN_TOP, 0, WIN_BOTTOM); sky.addColorStop(0, rgba(110, 140, 200, 0.34)); sky.addColorStop(1, rgba(120, 130, 170, 0.12))
		ctx.fillStyle = sky; ctx.fillRect(x - WIN_W / 2, WIN_TOP, WIN_W, WIN_BOTTOM - WIN_TOP)
	var k = Vector2(wall_vp.size) / Vector2(wall_vp.size_2d_override)
	var sx = maxf(0.0, floorf(cam.x)); var sw = minf(VW + 2, COLS * T - sx)
	ctx.image(wall_vp.get_texture().get_rid(), Rect2(sx - cam.x, 0, sw, VH), Rect2(sx * k.x, 0, sw * k.x, VH * k.y))
	ctx.save(); ctx.globalCompositeOperation = "lighter"  # moonlight falling in through each window
	for wx in wall_windows:
		var x = wx - cam.x
		if x < -400 or x > VW + 120: continue
		var g = ctx.createLinearGradient(x, WIN_TOP + 60, x + 120, 600); g.addColorStop(0, rgba(150, 175, 215, 0.11)); g.addColorStop(1, rgba(150, 175, 215, 0))
		ctx.fillStyle = g; ctx.beginPath(); ctx.moveTo(x - WIN_W / 2, WIN_TOP + 60); ctx.lineTo(x + WIN_W / 2, WIN_TOP + 60); ctx.lineTo(x + WIN_W / 2 + 170, 600); ctx.lineTo(x - 10, 600); ctx.fill()
	ctx.restore()

func drawRays() -> void:
	ctx.save(); ctx.globalCompositeOperation = "lighter"
	var ox = -fposmod(cam.x * 0.3, BW)
	for rep in [0, BW, BW * 2]:
		for w in WINDOWS:
			var x = w.x + ox + rep
			if x < -400 or x > VW + 100: continue
			var g = ctx.createLinearGradient(x, w.y, x + 260, 700); g.addColorStop(0, rgba(150, 175, 215, 0.10)); g.addColorStop(1, rgba(150, 175, 215, 0))
			ctx.fillStyle = g; ctx.beginPath(); ctx.moveTo(x, w.y); ctx.lineTo(x + w.w, w.y); ctx.lineTo(x + w.w + 300, 720); ctx.lineTo(x + 180, 720); ctx.fill()
	ctx.restore()
func drawTorch(t) -> void:
	var x = t.x - cam.x; var y = t.y
	if x < -60 or x > VW + 60: return
	var f = sin(stateT * 13 + t.ph) * 2 + sin(stateT * 7.3 + t.ph) * 1.5
	ctx.fillStyle = "#2a2622"; ctx.fillRect(x - 3, y, 6, 26); ctx.fillRect(x - 10, y + 22, 20, 5)
	ctx.fillStyle = "#3a332c"; ctx.beginPath(); ctx.moveTo(x - 9, y); ctx.lineTo(x + 9, y); ctx.lineTo(x + 5, y + 10); ctx.lineTo(x - 5, y + 10); ctx.fill()
	ctx.fillStyle = "#ff7a1a"; ell(x, y - 8, 7, 14 + f)
	ctx.fillStyle = "#ffc24a"; ell(x, y - 5, 4, 9 + f * 0.6)
	ctx.fillStyle = "#fff2c0"; ell(x, y - 2, 2, 4)
func drawCandle(k) -> void:
	var x = k.x - cam.x
	if x < -20 or x > VW + 20: return
	var f = sin(stateT * 11 + k.ph) * 1
	ctx.fillStyle = "#ffb347"; ell(x, k.y - 4, 2.2, 4.5 + f)
	ctx.fillStyle = "#fff2c0"; ell(x, k.y - 3, 1, 2)
func drawShrine(s) -> void:
	var x = s.x - cam.x; var y = s.y
	if x < -120 or x > VW + 120: return
	ctx.fillStyle = "#3a3d47"; ctx.fillRect(x - 26, y - 14, 52, 14); ctx.fillStyle = "#4b4f5b"; ctx.fillRect(x - 22, y - 26, 44, 12); ctx.fillStyle = "#5c606c"; ctx.fillRect(x - 22, y - 26, 44, 2)
	ctx.fillStyle = "#2a2c33"; ctx.fillRect(x - 3, y - 110, 6, 86)
	ctx.strokeStyle = "#2a2c33"; ctx.lineWidth = 5; ctx.beginPath(); ctx.moveTo(x, y - 108); ctx.quadraticCurveTo(x + 26, y - 120, x + 24, y - 96); ctx.stroke()
	var lx = x + 24; var ly = y - 90
	ctx.fillStyle = "#1e2026"; ctx.fillRect(lx - 11, ly - 2, 22, 4); ctx.fillRect(lx - 9, ly + 24, 18, 4)
	ctx.strokeStyle = "#2a2c33"; ctx.lineWidth = 2; ctx.strokeRect(lx - 9, ly + 2, 18, 22); ctx.beginPath(); ctx.moveTo(lx, ly + 2); ctx.lineTo(lx, ly + 24); ctx.stroke()
	if s.lit:
		var f = sin(stateT * 10) * 1.5
		ctx.fillStyle = "#ffb347"; ell(lx, ly + 13, 5, 8 + f); ctx.fillStyle = "#fff2c0"; ell(lx, ly + 15, 2.5, 4)
	else:
		ctx.fillStyle = "#3a2a1a"; ctx.fillRect(lx - 3, ly + 16, 6, 6)
	ctx.strokeStyle = "#c89a5a" if s.lit else "#5a5040"; ctx.lineWidth = 1.5; ctx.beginPath(); ctx.arc(x, y - 20, 4, 0, 7); ctx.moveTo(x - 9, y - 20); ctx.lineTo(x + 9, y - 20); ctx.stroke()
	var near = state == "play" and absf(P.x + P.w / 2 - s.x) < 50 and absf(P.y + P.h - s.y) < 20 and P.act == null
	if near: prompt(x, y - 150, "↑  Rasten")
func drawPickup(b) -> void:
	var x = b.x + 8 - cam.x; var y = b.y + 8 + sin(b.ph * 2.5) * 4
	ctx.fillStyle = "#e6f3ff"; circ(x, y, 3); eye(x, y, 26, rgba(140, 200, 255, 0.55))

func drawGate() -> void:
	if not gateClosed and bossDead: return
	var x = GATE_COL * T - cam.x
	if x < -80 or x > VW + 80: return
	ctx.save(); ctx.globalCompositeOperation = "lighter"
	for i in range(6):
		var yy = 80 + i * 90 + sin(stateT * 1.5 + i) * 20
		glowAt(x + 20, yy, 90, rgba(220, 225, 235, 0.22 if gateClosed else 0.09))
	ctx.restore()
	if gateClosed:
		ctx.fillStyle = rgba(210, 215, 225, 0.12); ctx.fillRect(x, 80, T, 520)
func drawBanners() -> void:
	# a hanging school banner every ~34 tiles (behind the tiles, dim, so it stays a background detail)
	var first = maxi(0, floori((cam.x - 120) / (34 * T)))
	for i in range(first, first + 3):
		var bxw = (14 + i * 34 + (level * 7) % 11) * T
		if bxw < 6 * T or bxw > (COLS - 6) * T: continue
		if absi(int(bxw / T) - GATE_COL) < 10 or (BOSS_TX > 0 and absi(int(bxw / T) - BOSS_TX) < 8): continue
		var x = bxw - cam.x
		if x < -140 or x > VW + 140: continue
		var sw = sin(stateT * 0.9 + i) * 2.0
		ctx.fillStyle = "#2a2118"; ctx.fillRect(x - 62, 78, 124, 8)
		ctx.fillStyle = "#6a5030"; ctx.fillRect(x - 66, 76, 8, 12); ctx.fillRect(x + 58, 76, 8, 12)
		ctx.fillStyle = "#1c2a3a"
		ctx.beginPath(); ctx.moveTo(x - 54, 86); ctx.lineTo(x + 54, 86); ctx.lineTo(x + 54 + sw, 262)
		ctx.lineTo(x + sw, 292); ctx.lineTo(x - 54 + sw, 262); ctx.closePath(); ctx.fill()
		ctx.strokeStyle = "#8a7550"; ctx.lineWidth = 2; ctx.stroke()
		ctx.save(); ctx.globalAlpha = 0.85
		var lt = logoTex(96)
		if lt.is_valid(): ctx.image(lt, Rect2(x - 48 + sw * 0.6, 108, 96, 96 * LOGO_H / LOGO_W))
		ctx.restore()

func drawBarriers() -> void:
	if level != TUTORIAL: return
	for g in TUT_GATES:
		var x = g.col * T - cam.x
		if tut[g.key] or x < -80 or x > VW + 80: continue
		ctx.save(); ctx.globalCompositeOperation = "lighter"
		for i in range(6):
			glowAt(x + 20, 80 + i * 90 + sin(stateT * 1.5 + i) * 20, 70, rgba(150, 190, 255, 0.28))
		ctx.restore()
		ctx.fillStyle = rgba(170, 200, 255, 0.22); ctx.fillRect(x, 80, T, 520)
func keyW(k: String) -> float:
	ctx.setfont(17)
	return ctx.measure(k) + 8 if k in ["oder", "+"] else maxf(34.0, ctx.measure(k) + 20)
# parchment sign: title, keys drawn as ink key caps, one short hint
func drawSigns() -> void:
	if level != TUTORIAL: return
	for st in TUT_STEPS:
		var x = (st.from + 6) * T - cam.x
		if x < -220 or x > VW + 220: continue
		var done = st.gate != "" and tut[st.gate]
		var row = 0.0
		for k in st.keys: row += keyW(k) + 8
		ctx.setfont(24); ctx.spacing = 2.0
		var w = ctx.measure(st.title); ctx.spacing = 0.0
		w = ceilf(maxf(220.0, maxf(w, row) + 56))
		var y = 190.0
		parchment(x - w / 2, y, w, 124, 11 + int(w) % 31, 1.0, true)
		var title = st.title
		if st.gate == "heavy": title = "Feuerschlag" if CH().element == "fire" else "Tintenstrich"
		inkTxt(title, x, y + 25, 24, "#2f5a2a" if done else RED_INK, "center", 2)
		var kx = x - (row - 8) / 2.0
		for k in st.keys:
			var kw = keyW(k)
			if k in ["oder", "+"]: inkTxt(k, kx + kw / 2, y + 63, 15, "#6a5236")
			else:
				ctx.fillStyle = "#f4ead0"; ctx.beginPath(); ctx.roundRect(kx, y + 48, kw, 30, 5); ctx.fill()
				ctx.strokeStyle = "#8a7048"; ctx.lineWidth = 1.5; ctx.stroke()
				inkTxt(k, kx + kw / 2, y + 63, 17, INK)
			kx += kw + 8
		var hint = st.hint
		if st.gate == "ability": hint = "Sense erglüht" if CH().element == "fire" else "Tintenklinge"
		inkTxt("✓ geschafft" if done else hint, x, y + 103, 16, "#2f5a2a" if done else "#5a4632", "center", 1)
	prompt(VW / 2.0, VH - 30, "ENTER: überspringen", true)

func drawDoor() -> void:
	var d = exitDoor; var x = d.x - cam.x
	if x < -200 or x > VW + 100: return
	ctx.fillStyle = "#2a2c33"; ctx.beginPath(); ctx.moveTo(x - 14, d.y + d.h); ctx.lineTo(x - 14, d.y + 30); ctx.arc(x + d.w / 2, d.y + 30, d.w / 2 + 14, PI, 0); ctx.lineTo(x + d.w + 14, d.y + d.h); ctx.fill()
	if bossDead:
		var g = ctx.createLinearGradient(0, d.y, 0, d.y + d.h); g.addColorStop(0, "#fff3d0"); g.addColorStop(1, "#e6c47a"); ctx.fillStyle = g
	else: ctx.fillStyle = "#3d2a1c"
	ctx.beginPath(); ctx.moveTo(x, d.y + d.h); ctx.lineTo(x, d.y + 30); ctx.arc(x + d.w / 2, d.y + 30, d.w / 2, PI, 0); ctx.lineTo(x + d.w, d.y + d.h); ctx.fill()
	if not bossDead:
		ctx.strokeStyle = "#24180f"; ctx.lineWidth = 3
		for i in range(1, 4):
			ctx.beginPath(); ctx.moveTo(x + i * 20, d.y + 6); ctx.lineTo(x + i * 20, d.y + d.h); ctx.stroke()
		ctx.fillStyle = "#6a6050"; ctx.fillRect(x + 6, d.y + 60, d.w - 12, 8); ctx.fillRect(x + 6, d.y + 110, d.w - 12, 8)

# ===================================================================== characters
func dash_smear(pp, cx, f, c0, c1) -> void:
	ctx.translate(cx, pp.y + 20); ctx.scale(1.3, 0.85); ctx.translate(-cx, -pp.y - 20)
	ctx.save(); ctx.globalCompositeOperation = "lighter"
	var sg = ctx.createLinearGradient(cx - f * 110, 0, cx, 0); sg.addColorStop(0, c0); sg.addColorStop(1, c1)
	ctx.fillStyle = sg; ctx.fillRect(minf(cx, cx - f * 110), pp.y + 8, 110, 22); ctx.restore()

func drawKnight(pp, camx, t) -> void:
	if pp.inv > 0.05 and (pp.act == null or pp.act.type != "dash") and floori(pp.inv * 16) % 2 == 1: return
	var f = pp.face; var cx = pp.x + pp.w / 2 - camx; var fy = pp.y + pp.h; var A = pp.act; var hpk = clampf(pp.hp / pp.maxHp, 0, 1)
	ctx.save()
	for g in pp.ghosts:
		var gx = g.x + pp.w / 2 - camx; var al = g.l / 0.22
		ctx.globalAlpha = al * 0.4; ctx.fillStyle = "#ffb070"
		ctx.fillRect(gx - 9, g.y + 8, 18, 26); ell(gx, g.y + 4, 18, 4)
	ctx.globalAlpha = 1.0
	if A != null and A.type == "dash": dash_smear(pp, cx, f, rgba(255, 160, 80, 0), rgba(255, 190, 120, 0.45))
	var kneel = 8 if (A != null and A.type == "rest") else 0
	var y = pp.y + kneel
	var vx = pp.vx; var moving = absf(vx) > 10 and pp.ground; var sway = sin(t * 6) * 3; var flow = clampf(-vx / 300, -1, 1) * 14 * f
	ctx.fillStyle = "#1d1418"
	ctx.beginPath(); ctx.moveTo(cx - f * 4, y + 12)
	ctx.quadraticCurveTo(cx - f * (14 - flow), y + 22, cx - f * (19 + absf(flow) + sway), fy - 1)
	for i in range(6): ctx.lineTo(cx - f * (19 + absf(flow)) + f * i * 6 + (0.0 if i % 2 == 1 else sway * 0.5), fy - 1 - (i % 2) * 7)
	ctx.lineTo(cx + f * 8, y + 14); ctx.closePath(); ctx.fill()
	ctx.strokeStyle = "#7a2228"; ctx.lineWidth = 1.5; ctx.stroke()
	ctx.strokeStyle = "#3c3c48"; ctx.lineWidth = 4; ctx.lineCap = "round"
	var step = sin(pp.run / 9) * 6 if moving else 0.0
	var air = 3 if not pp.ground else 0
	ctx.beginPath(); ctx.moveTo(cx - 4, fy - 9); ctx.lineTo(cx - 4 + step, fy - air); ctx.moveTo(cx + 4, fy - 9); ctx.lineTo(cx + 4 - step, fy - air); ctx.stroke()
	var wg = ctx.createLinearGradient(cx - 10, 0, cx + 10, 0); wg.addColorStop(0, "#bba67a"); wg.addColorStop(0.4, "#f4ecd6"); wg.addColorStop(1, "#9c8a60")
	ctx.fillStyle = wg; ctx.beginPath(); ctx.roundRect(cx - 9, y + 5, 18, fy - 9 - (y + 5), 3); ctx.fill()
	ctx.fillStyle = "#f7f0dc"
	for d in [[-7, 9], [-2, 15], [4, 7]]:
		ctx.beginPath(); ctx.roundRect(cx + d[0], y + 5, 3, d[1], 1.5); ctx.fill(); circ(cx + d[0] + 1.5, y + 5 + d[1], 2)
	ctx.fillStyle = "#2a1a14"; ctx.fillRect(cx - 9, fy - 17, 18, 3)
	ctx.fillStyle = "#c9a24a"; ctx.fillRect(cx - 2, fy - 17, 4, 3)
	ctx.fillStyle = "#7a2228"; ctx.beginPath(); ctx.moveTo(cx - 6, fy - 14); ctx.lineTo(cx + 6, fy - 14); ctx.lineTo(cx, fy - 7); ctx.fill()
	ctx.fillStyle = "#4a4a58"; ell(cx, y + 15, 12, 4)
	ctx.fillStyle = "#6a6a7a"; ctx.fillRect(cx - 10, y + 13, 20, 1.5)
	ctx.fillStyle = "#ffcf6a"; ctx.fillRect(cx + f * 2 - 5, y + 8, 3.5, 1.8); ctx.fillRect(cx + f * 2 + 1.5, y + 8, 3.5, 1.8)
	eye(cx + f * 2, y + 9, 10, rgba(255, 170, 60, 0.55))
	ctx.fillStyle = "#3a3a46"; ctx.beginPath(); ctx.moveTo(cx - 10, y + 3); ctx.quadraticCurveTo(cx - 9, y - 7, cx - 3, y - 9); ctx.lineTo(cx + 3, y - 9); ctx.quadraticCurveTo(cx + 9, y - 7, cx + 10, y + 3); ctx.fill()
	ctx.fillStyle = "#7a2228"; ctx.fillRect(cx - 10, y - 1, 20, 2.5)
	ctx.fillStyle = "#2a2a34"; ell(cx + f, y + 4, 20, 4.5)
	ctx.strokeStyle = "#8a8a9c"; ctx.lineWidth = 1; ctx.beginPath(); ctx.ellipse(cx + f, y + 4, 20, 4.5, 0, PI, 0); ctx.stroke()
	ctx.strokeStyle = "#1a1210"; ctx.lineWidth = 1.5; ctx.beginPath(); ctx.moveTo(cx, y - 9); ctx.lineTo(cx, y - 13); ctx.stroke()
	var k = 0.4 + 0.6 * hpk
	var heat = 0.0; var charging = A != null and A.type == "charge"
	if charging: heat = clampf(A.t / A.dur, 0, 1)
	elif pp.get("buffT", 0.0) > 0: heat = clampf(pp.buffT, 0, 1)
	var fh = (11 + sin(t * 14) * 1.6 + sin(t * 9.3) * 1) * k * (1.0 + (1.8 * heat if charging else 0.35 * heat))
	var lean = clampf(-vx / 320, -1, 1) * 6 + sin(t * 5) * 1
	var by = y - 12
	for fl in [[5 * k, fh, "#ff5a3a" if hpk < 0.3 else "#ff8a2a"], [3.4 * k, fh * 0.7, "#ffd166"], [1.8 * k, fh * 0.42, "#fff6d8"]]:
		var w = fl[0]; var h = fl[1]
		ctx.fillStyle = fl[2]; ctx.beginPath(); ctx.moveTo(cx - w, by); ctx.quadraticCurveTo(cx - w * 1.2, by - h * 0.55, cx + lean * h / fh, by - h); ctx.quadraticCurveTo(cx + w * 1.2, by - h * 0.55, cx + w, by); ctx.arc(cx, by, w, 0, PI); ctx.fill()
	eye(cx + lean * 0.5, by - fh * 0.45, 24 + 22 * hpk, rgba(255, 170, 70, 0.75))
	if A != null and A.type == "heal":
		var hx = cx + f * 12; var hy = y + 6 - minf(1.0, A.t * 4) * 6
		ctx.fillStyle = "#e88a2a"; circ(hx, hy, 5); ctx.fillStyle = "#a07850"; ctx.fillRect(hx - 2, hy - 9, 4, 5); eye(hx, hy, 40, rgba(255, 150, 60, 0.6))
	var sx = cx + f * 4; var sy = y + 18; var ang = pp.swAng; var heavy = A != null and A.get("heavy", false); var L = 74.0 if heavy else 64.0
	if pp.trail != 0 and A != null and A.type == "atk":
		ctx.save(); ctx.globalCompositeOperation = "lighter"
		for i in range(5):
			var from = A.s0 + (ang - A.s0) * (i / 5.0)
			ctx.strokeStyle = rgba(255, 215, 170, 0.06 + i * 0.06).lerp(rgba(255, 110, 30, 0.1 + i * 0.08), heat); ctx.lineWidth = 22 - i * 3
			ctx.beginPath(); ctx.arc(sx, sy, L + 14, minf(from, ang), maxf(from, ang)); ctx.stroke()
		ctx.restore()
	ctx.save(); ctx.translate(sx, sy); ctx.rotate(ang)
	ctx.strokeStyle = "#4a2e1a"; ctx.lineWidth = 4; ctx.beginPath(); ctx.moveTo(-14, 0); ctx.lineTo(L, 0); ctx.stroke()
	ctx.strokeStyle = "#7a5030"; ctx.lineWidth = 1.2; ctx.beginPath(); ctx.moveTo(-12, -1); ctx.lineTo(L - 2, -1); ctx.stroke()
	ctx.strokeStyle = "#2a1a10"; ctx.lineWidth = 2
	for gx in [2, 8, 14]:
		ctx.beginPath(); ctx.moveTo(gx, -2.5); ctx.lineTo(gx + 2, 2.5); ctx.stroke()
	var side = (signf(A.s1 - A.s0) if signf(A.s1 - A.s0) != 0 else 1.0) if (A != null and A.type == "atk") else 1.0
	ctx.save(); ctx.translate(L, 0); ctx.scale(1, side)
	var bl = ctx.createLinearGradient(0, 0, -30, 44)
	bl.addColorStop(0, Color("#f2f5fa").lerp(Color("#fff3b8"), heat)); bl.addColorStop(1, Color("#5e6674").lerp(Color("#d8320c"), heat))
	ctx.fillStyle = bl; ctx.beginPath(); ctx.moveTo(3, -3); ctx.quadraticCurveTo(12, 24, -28, 46); ctx.quadraticCurveTo(-6, 24, -4, 3); ctx.closePath(); ctx.fill()
	ctx.strokeStyle = rgba(15, 15, 25, 0.6); ctx.lineWidth = 1; ctx.stroke()
	ctx.strokeStyle = rgba(255, 255, 255, 0.75); ctx.beginPath(); ctx.moveTo(4, 1); ctx.quadraticCurveTo(12, 24, -26, 45); ctx.stroke()
	ctx.restore()
	ctx.fillStyle = "#9a7a32"; ctx.fillRect(L - 6, -4, 9, 8)
	ctx.fillStyle = "#2a2a30"; ctx.fillRect(L - 9, -14 * side, 6, 9 * side)
	ctx.fillStyle = "#ffcf6a"; ctx.fillRect(L - 8, -12.5 * side, 4, 6 * side)
	ctx.restore()
	eye(sx + cos(ang) * (L - 6) + sin(ang) * 9 * side, sy + sin(ang) * (L - 6) - cos(ang) * 9 * side, 20, rgba(255, 190, 90, 0.55))
	if heat > 0:
		# red-hot blade glows (pulses slightly while the buff runs)
		var gx = sx + cos(ang) * (L - 4) + sin(ang) * 18 * side; var gy = sy + sin(ang) * (L - 4) - cos(ang) * 18 * side
		eye(gx, gy, 30 + 14 * heat + sin(t * 9) * 3, rgba(255, 90, 20, 0.55 * heat))
	ctx.restore()

func drawTintling(pp, camx, t) -> void:
	if pp.inv > 0.05 and (pp.act == null or pp.act.type != "dash") and floori(pp.inv * 16) % 2 == 1: return
	var f = pp.face; var cx = pp.x + pp.w / 2 - camx; var fy = pp.y + pp.h; var A = pp.act
	ctx.save()
	for g in pp.ghosts:
		var gx = g.x + pp.w / 2 - camx; var al = g.l / 0.22
		ctx.globalAlpha = al * 0.45; ctx.fillStyle = "#7fa8ff"
		ell(gx, g.y + 22, 13, 9); circ(gx + g.f * 2, g.y + 4, 10)
	ctx.globalAlpha = 1.0
	if A != null and A.type == "dash": dash_smear(pp, cx, f, rgba(140, 180, 255, 0), rgba(160, 200, 255, 0.45))
	var kneel = 8 if (A != null and A.type == "rest") else 0
	var y = pp.y + kneel
	var vx = pp.vx; var mov = absf(vx) > 10 and pp.ground
	var sway = sin(t * 6) * 3; var flow = clampf(-vx / 300, -1, 1) * 14 * f
	ctx.fillStyle = "#0e101a"
	ctx.beginPath(); ctx.moveTo(cx - f * 2, y + 12)
	ctx.quadraticCurveTo(cx - f * (16 - flow), y + 24, cx - f * (20 + absf(flow) + sway), fy - 2)
	for i in range(6): ctx.lineTo(cx - f * (20 + absf(flow)) + f * i * 6 + (0.0 if i % 2 == 1 else sway * 0.5), fy - 2 - (i % 2) * 6)
	ctx.lineTo(cx + f * 9, y + 16); ctx.closePath(); ctx.fill()
	ctx.strokeStyle = "#2b3350"; ctx.lineWidth = 1.5; ctx.stroke()
	ctx.strokeStyle = "#c8d6ec"; ctx.lineWidth = 3; ctx.lineCap = "round"
	var step = sin(pp.run / 9) * 6 if mov else 0.0
	var air = 3 if not pp.ground else 0
	ctx.beginPath(); ctx.moveTo(cx - 4, fy - 10); ctx.lineTo(cx - 4 + step, fy - air); ctx.moveTo(cx + 4, fy - 10); ctx.lineTo(cx + 4 - step, fy - air); ctx.stroke()
	ctx.fillStyle = "#141a2e"; ctx.strokeStyle = "#c8d6ec"; ctx.lineWidth = 2
	ctx.beginPath(); ctx.ellipse(cx, fy - 16, 11, 9, 0, 0, 7); ctx.fill(); ctx.stroke()
	ctx.fillStyle = "#c2552d"; ctx.beginPath(); ctx.moveTo(cx - 10, y + 14); ctx.lineTo(cx + 10, y + 14); ctx.lineTo(cx + 9, y + 19); ctx.lineTo(cx - 9, y + 19); ctx.fill()
	ctx.beginPath(); ctx.moveTo(cx - f * 6, y + 16); ctx.quadraticCurveTo(cx - f * (16 + absf(flow)), y + 14 + sway, cx - f * (24 + absf(flow)), y + 22 + sway); ctx.lineTo(cx - f * (20 + absf(flow)), y + 26 + sway); ctx.quadraticCurveTo(cx - f * 12, y + 20, cx, y + 19); ctx.fill()
	ctx.fillStyle = "#0e101a"; ctx.beginPath(); ctx.moveTo(cx - 14, y + 14); ctx.quadraticCurveTo(cx - 15, y - 8, cx - f * 2, y - 10); ctx.quadraticCurveTo(cx + 16, y - 6, cx + 14, y + 14); ctx.fill()
	ctx.fillStyle = "#141a2e"; ctx.beginPath(); ctx.arc(cx + f * 2, y + 4, 10, 0, 7); ctx.fill(); ctx.strokeStyle = "#c8d6ec"; ctx.lineWidth = 1.5; ctx.stroke()
	ctx.fillStyle = "#ffd166"; circ(cx + f * 5, y + 4, 3.6)
	eye(cx + f * 5, y + 4, 22, rgba(255, 200, 90, 0.75))
	if A != null and A.type == "heal":
		var hx = cx + f * 12; var hy = y + 4 - minf(1.0, A.t * 4) * 6
		ctx.fillStyle = "#e88a2a"; circ(hx, hy, 5); ctx.fillStyle = "#a07850"; ctx.fillRect(hx - 2, hy - 9, 4, 5); eye(hx, hy, 40, rgba(255, 150, 60, 0.6))
	var sx = cx + f * 4; var sy = y + 18; var ang = pp.swAng; var ln = 80.0 if (A != null and A.get("heavy", false)) else 69.0
	if pp.trail != 0 and A != null and A.type == "atk":
		ctx.save(); ctx.globalCompositeOperation = "lighter"
		for i in range(5):
			var from = A.s0 + (ang - A.s0) * (i / 5.0)
			ctx.strokeStyle = rgba(200, 220, 255, 0.06 + i * 0.06); ctx.lineWidth = 18 - i * 2.5
			ctx.beginPath(); ctx.arc(sx, sy, ln - 6, minf(from, ang), maxf(from, ang)); ctx.stroke()
		ctx.restore()
	ctx.save(); ctx.translate(sx, sy); ctx.rotate(ang)
	ctx.fillStyle = "#8a6a2a"; ctx.fillRect(-4, -2, 8, 4); ctx.fillStyle = "#c9a24a"; ctx.fillRect(4, -5, 3, 10)
	var bg = ctx.createLinearGradient(0, -3, 0, 3); bg.addColorStop(0, "#f0f4fa"); bg.addColorStop(1, "#8e9aac")
	ctx.fillStyle = bg; ctx.beginPath(); ctx.moveTo(7, -3); ctx.lineTo(ln - 8, -2.5); ctx.lineTo(ln, 0); ctx.lineTo(ln - 8, 2.5); ctx.lineTo(7, 3); ctx.fill()
	ctx.fillStyle = "#141a2e"; ctx.beginPath(); ctx.moveTo(ln - 10, -1); ctx.lineTo(ln, 0); ctx.lineTo(ln - 10, 1); ctx.fill()
	var bt = pp.get("buffT", 0.0)
	if bt > 0:
		# ink creeps from the guard to the tip, then drips off as the buff runs out
		var coat = clampf((7.0 - bt) / 0.35, 0, 1) * clampf(bt / 0.6, 0, 1)
		var e = 7 + (ln - 7) * coat
		ctx.fillStyle = "#0b0f24"; ctx.beginPath(); ctx.moveTo(7, -4.2); ctx.lineTo(e - 4, -3.6)
		for i in range(4): ctx.lineTo(e - 4 - i * (e - 11) / 4.0, 3.6 + (2.5 + sin(t * 3 + i) * 1.2) * float(i % 2 == 0))
		ctx.lineTo(7, 4.2); ctx.closePath(); ctx.fill()
		ctx.fillStyle = rgba(110, 140, 255, 0.55); ctx.fillRect(9, -3, maxf(0.0, e - 14), 1.2)
	ctx.restore()
	if bt > 0: eye(sx + cos(ang) * ln * 0.7, sy + sin(ang) * ln * 0.7, 18, rgba(80, 110, 255, 0.35))
	ctx.restore()

func slowTint(e) -> Color:
	if e.is_empty() or e.get("slowT", 0.0) <= 0: return Color.WHITE
	return Color.WHITE.lerp(Color(0.38, 0.42, 0.6), clampf(e.slowT / 0.5, 0, 1))

func drawInk() -> void:
	for d in inkDrops:
		var x = d.x - cam.x
		if x < -20 or x > VW + 20: continue
		ctx.save(); ctx.translate(x, d.y); ctx.rotate(atan2(d.vy, d.vx))
		ctx.fillStyle = rgba(90, 120, 255, 0.45); ell(0, 0, d.r * 2.0 + 1.5, d.r + 1.5)
		ctx.fillStyle = "#0b0f24"; ell(0, 0, d.r * 1.7, d.r)
		ctx.fillStyle = rgba(150, 175, 255, 0.85); circ(d.r * 0.5, -d.r * 0.35, d.r * 0.35)
		ctx.restore()
		eye(x, d.y, 14, rgba(80, 110, 255, 0.35))

func drawPlayer() -> void:
	if state == "dead": return
	if P.char == "tint": drawTintling(P, cam.x, stateT)
	else: drawKnight(P, cam.x, stateT)

func drawEnemy(e) -> void:
	var x = e.x - cam.x; var cx = x + e.w / 2; var fy = e.y + e.h; var fl = e.flash > 0; var f = e.dir; var y = e.y
	if x < -150 or x > VW + 150: return
	ctx.save(); ctx.lineCap = "round"
	if e.t == "h":
		var st = sin(e.ph * 9) * 5 if (e.st == "chase" or e.st == "idle") else 0.0
		ctx.strokeStyle = cc("#2a2420", fl); ctx.lineWidth = 4
		ctx.beginPath(); ctx.moveTo(cx - 5, fy - 16); ctx.lineTo(cx - 5 + st, fy); ctx.moveTo(cx + 5, fy - 16); ctx.lineTo(cx + 5 - st, fy); ctx.stroke()
		ctx.fillStyle = cc("#3d3630", fl)
		ctx.beginPath(); ctx.moveTo(cx - 12, y + 14); ctx.lineTo(cx + 12, y + 14); ctx.lineTo(cx + 14, fy - 12)
		for i in range(5): ctx.lineTo(cx + 14 - i * 7, fy - 12 + (i % 2) * 7)
		ctx.closePath(); ctx.fill()
		ctx.fillStyle = cc("#2a241f", fl); ctx.fillRect(cx - 12, y + 28, 24, 4)
		ctx.fillStyle = cc("#5c616b", fl); ell(cx - f * 4, y + 16, 11, 7)
		ctx.fillStyle = cc("#6b4a30", fl); ctx.fillRect(cx - f * 8, y + 14, 4, 3)
		ctx.fillStyle = cc("#2e2924", fl); ctx.beginPath(); ctx.moveTo(cx - 10, y + 14); ctx.quadraticCurveTo(cx - 12, y - 6, cx + f * 6, y - 4); ctx.quadraticCurveTo(cx + 12, y + 2, cx + 10, y + 14); ctx.fill()
		ctx.fillStyle = "#07060a"; ell(cx + f * 3, y + 6, 5, 6)
		eye(cx + f * 4, y + 6, 10, rgba(255, 90, 60, 0.95) if e.st == "wind" else rgba(255, 120, 80, 0.6), "#ff9a70")
		var ax = cx + f * 6; var ay = y + 20; var ang = e.arm if f > 0 else PI - e.arm
		ctx.save(); ctx.translate(ax, ay); ctx.rotate(ang)
		ctx.fillStyle = cc("#4a3a2a", fl); ctx.fillRect(-3, -2, 8, 4)
		ctx.fillStyle = cc("#8d877c", fl); ctx.beginPath(); ctx.moveTo(5, -3); ctx.lineTo(40, -2); ctx.lineTo(44, 1); ctx.lineTo(36, 3); ctx.lineTo(5, 3); ctx.fill()
		ctx.fillStyle = "#5a3a22"; ctx.fillRect(16, -2, 6, 3)
		ctx.restore()
		if e.st == "swing":
			ctx.save(); ctx.globalCompositeOperation = "lighter"; ctx.strokeStyle = rgba(255, 180, 140, 0.35); ctx.lineWidth = 10; ctx.beginPath()
			ctx.arc(ax, ay, 40, -1.6 if f > 0 else PI + 1.6, 1.2 if f > 0 else PI - 1.2, f < 0); ctx.stroke(); ctx.restore()
	elif e.t == "a":
		ctx.strokeStyle = cc("#22201c", fl); ctx.lineWidth = 3.5; ctx.beginPath(); ctx.moveTo(cx - 4, fy - 14); ctx.lineTo(cx - 6, fy); ctx.moveTo(cx + 4, fy - 14); ctx.lineTo(cx + 6, fy); ctx.stroke()
		ctx.fillStyle = cc("#2f3a2e", fl); ctx.beginPath(); ctx.moveTo(cx, y - 6); ctx.quadraticCurveTo(cx - 16, y + 6, cx - 14, fy - 8)
		for i in range(5): ctx.lineTo(cx - 14 + i * 7, fy - 8 - (i % 2) * 6)
		ctx.quadraticCurveTo(cx + 16, y + 6, cx, y - 6); ctx.fill()
		ctx.fillStyle = "#06070a"; ell(cx + f * 3, y + 7, 5, 6)
		eye(cx + f * 4, y + 7, 9, rgba(190, 255, 160, 0.6), "#c8ffb0")
		var aiming = e.st == "aim"
		var pull = clampf(1 - e.stT / 1.0, 0, 1) if aiming else 0.0
		var bx = cx + f * 12; var by = y + 20
		ctx.strokeStyle = cc("#5a4028", fl); ctx.lineWidth = 3; ctx.beginPath(); ctx.arc(bx - f * 10, by, 18, -1.2 if f > 0 else PI + 1.2, 1.2 if f > 0 else PI - 1.2, f < 0); ctx.stroke()
		var tipx = bx - f * 10 + f * cos(1.2) * 18
		ctx.strokeStyle = "#cfc6b0"; ctx.lineWidth = 1; ctx.beginPath(); ctx.moveTo(tipx, by - 17); ctx.lineTo(bx - f * (pull * 12), by); ctx.lineTo(tipx, by + 17); ctx.stroke()
		if aiming:
			ctx.strokeStyle = "#a89a80"; ctx.lineWidth = 2; ctx.beginPath(); ctx.moveTo(bx - f * pull * 12, by); ctx.lineTo(bx + f * 20, by); ctx.stroke()
			if pull > 0.6: eye(bx + f * 20, by, 12, rgba(255, 240, 200, 0.5))
	elif e.t == "f":
		var flap = sin(e.ph * 20); var dive = e.st == "dive"
		ctx.save(); ctx.globalCompositeOperation = "lighter"
		for s in [-1, 1]:
			ctx.glowE(cx + s * 14, y + 10 - flap * 3, 20, 8 + flap * 7 * (0.3 if dive else 1.0), Color(1, 1, 1, 0.9) if fl else rgba(255, 140, 60, 0.55))
		ctx.restore()
		ctx.fillStyle = cc("#1c1410", fl); ell(cx, y + 14, 7, 12)
		ctx.strokeStyle = "#1c1410"; ctx.lineWidth = 1.5; ctx.beginPath(); ctx.moveTo(cx - 2, y + 3); ctx.quadraticCurveTo(cx - 8, y - 6, cx - 12, y - 4); ctx.moveTo(cx + 2, y + 3); ctx.quadraticCurveTo(cx + 8, y - 6, cx + 12, y - 4); ctx.stroke()
		eye(cx, y + 10, 30, rgba(255, 130, 50, 0.55))
	ctx.restore()
	drawEnemyBar(e, cx, y)

func drawEnemyBar(e, cx, y) -> void:
	if e.barT > 0 and e.hp > 0:
		var w = 50.0; var bx2 = cx - w / 2; var by2 = y - 18
		ctx.save(); ctx.globalAlpha = minf(1.0, e.barT)
		rough(bx2 - 2, by2 - 3, w + 4, 8, 3, 1.2); ctx.fillStyle = rgba(10, 8, 12, 0.85); ctx.fill()
		if e.ghost > e.hp:
			rough(bx2, by2 - 1, w * e.ghost / e.maxHp, 4, 5, 0.8); ctx.fillStyle = rgba(217, 176, 90, 0.6); ctx.fill()
		rough(bx2, by2 - 1.5, maxf(1.0, w * e.hp / e.maxHp), 5, 7, 1); ctx.fillStyle = "#b0302a"; ctx.fill()
		ctx.restore()
		for i in range(e.dmgNum.size()):
			var n = e.dmgNum[i]
			ctx.globalAlpha = minf(1.0, n.t * 2); ctx.setfont(16, true); ctx.fillStyle = "#efe3c4"; ctx.textAlign = "left"
			ctx.fillText(str(int(n.v)), bx2 + w + 8, by2 + 4 - i * 14 - (1.2 - n.t) * 10); ctx.globalAlpha = 1.0

func stunstars(cx, yy, ph) -> void:
	ctx.fillStyle = "#e6c47a"; ctx.setfont(22); ctx.textAlign = "center"; ctx.fillText("✦  ✦", cx, yy + sin(ph * 6) * 4)

func drawMorgrim(b) -> void:
	var x = b.x - cam.x; var cx = x + b.w / 2; var fy = b.y + b.h; var y = b.y; var f = b.dir; var fl = b.flash > 0
	if x < -300 or x > VW + 300: return
	var crouch = 6 if (b.st == "slamW" or b.st == "sweepW") else (10 if (b.st == "stun" or b.st == "stagger") else 0)
	var walk = sin(b.ph * (16 if b.st == "charge" else 7)) * 6 if (b.st == "walk" or b.st == "charge") else 0.0
	ctx.save(); ctx.lineCap = "round"
	ctx.fillStyle = cc("#2a1214", fl)
	ctx.beginPath(); ctx.moveTo(cx - f * 10, y + 30 + crouch); ctx.quadraticCurveTo(cx - f * 70, y + 70, cx - f * 64, fy - 6)
	for i in range(7): ctx.lineTo(cx - f * 64 + f * i * 12, fy - 6 - (i % 2) * 14)
	ctx.lineTo(cx + f * 10, y + 40); ctx.fill()
	ctx.fillStyle = cc("#2c2e35", fl)
	ctx.fillRect(cx - 26 + walk, fy - 40, 20, 40); ctx.fillRect(cx + 6 - walk, fy - 40, 20, 40)
	ctx.fillStyle = cc("#41444e", fl); ctx.fillRect(cx - 30 + walk, fy - 10, 28, 10); ctx.fillRect(cx + 2 - walk, fy - 10, 28, 10)
	var ty = y + 28 + crouch
	var g = ctx.createLinearGradient(cx - 44, 0, cx + 44, 0); g.addColorStop(0, "#2e3038"); g.addColorStop(0.5, "#575b67"); g.addColorStop(1, "#24262d")
	ctx.fillStyle = "#f4efe6" if fl else g
	ctx.beginPath(); ctx.moveTo(cx - 46, ty + 8); ctx.lineTo(cx + 46, ty + 8); ctx.lineTo(cx + 34, fy - 34); ctx.lineTo(cx - 34, fy - 34); ctx.closePath(); ctx.fill()
	ctx.strokeStyle = "#17181d"; ctx.lineWidth = 2; ctx.stroke()
	ctx.fillStyle = "#17181d"
	for i in range(4): circ(cx - 30 + i * 20, ty + 16, 2.5)
	ctx.strokeStyle = "#3a3c44"; ctx.lineWidth = 3; ctx.beginPath(); ctx.moveTo(cx - 30, ty + 40); ctx.lineTo(cx + 30, ty + 40); ctx.stroke()
	ctx.fillStyle = cc("#4a4d58", fl)
	ctx.beginPath(); ctx.ellipse(cx - 42, ty + 10, 18, 13, -0.3, 0, 7); ctx.fill(); ctx.beginPath(); ctx.ellipse(cx + 42, ty + 10, 18, 13, 0.3, 0, 7); ctx.fill()
	var hy = y + crouch
	var bg = ctx.createLinearGradient(cx - 30, 0, cx + 30, 0); bg.addColorStop(0, "#5a3f1c"); bg.addColorStop(0.45, "#b8873c"); bg.addColorStop(1, "#4a3216")
	ctx.fillStyle = "#f4efe6" if fl else bg
	ctx.beginPath(); ctx.moveTo(cx - 32, hy + 40); ctx.quadraticCurveTo(cx - 26, hy + 30, cx - 22, hy + 6); ctx.quadraticCurveTo(cx, hy - 14, cx + 22, hy + 6); ctx.quadraticCurveTo(cx + 26, hy + 30, cx + 32, hy + 40); ctx.closePath(); ctx.fill()
	ctx.fillStyle = cc("#3a2810", fl); ctx.fillRect(cx - 34, hy + 36, 68, 6); ctx.fillRect(cx - 4, hy - 14, 8, 8)
	ctx.strokeStyle = "#2a1c0a"; ctx.lineWidth = 2; ctx.beginPath(); ctx.moveTo(cx + 8, hy - 2); ctx.lineTo(cx + 2, hy + 10); ctx.lineTo(cx + 10, hy + 18); ctx.stroke()
	ctx.fillStyle = "#050405"; ctx.fillRect(cx - 20, hy + 20, 40, 6)
	var angry = b.phase == 2 or b.st in ["sweepW", "slamW", "chargeW"]
	eye(cx + f * 8, hy + 23, 26 if angry else 16, rgba(255, 90, 40, 0.95) if angry else rgba(255, 170, 90, 0.7), "#ffb08a" if angry else "#ffd0a0")
	eye(cx - f * 6, hy + 23, 20 if angry else 12, rgba(255, 90, 40, 0.8) if angry else rgba(255, 170, 90, 0.5), "#ffb08a" if angry else "#ffd0a0")
	var sx = cx + f * 36; var sy = ty + 14; var ang = b.club if f > 0 else PI - b.club
	ctx.save(); ctx.translate(sx, sy); ctx.rotate(ang)
	ctx.fillStyle = cc("#3a3c44", fl); ctx.fillRect(-6, -8, 34, 16)
	ctx.fillStyle = cc("#2a2018", fl); ctx.fillRect(26, -5, 78, 10)
	ctx.fillStyle = "#f4efe6" if fl else "#a8793a"; circ(116, 0, 22)
	ctx.fillStyle = "#f4efe6" if fl else "#d8a85a"; circ(112, -4, 9)
	ctx.strokeStyle = "#2a1a08"; ctx.lineWidth = 2; ctx.beginPath(); ctx.arc(116, 0, 22, 0, 7); ctx.stroke()
	ctx.restore()
	if b.st == "sweep":
		ctx.save(); ctx.globalCompositeOperation = "lighter"; ctx.strokeStyle = rgba(255, 170, 90, 0.4); ctx.lineWidth = 26; ctx.beginPath()
		ctx.arc(sx, sy, 112, -2.3 if f > 0 else PI + 2.3, b.club if f > 0 else PI - b.club, f < 0); ctx.stroke(); ctx.restore()
	if b.st == "stun" or b.st == "stagger": stunstars(cx, hy - 26, b.ph)
	ctx.restore()

func drawBoss(b) -> void:
	if bossDead: return
	if b.kind == "book": drawBook(b)
	elif b.kind == "statue": drawStatue(b)
	else: drawMorgrim(b)

func drawBook(b) -> void:
	var x = b.x - cam.x; var cx = x + b.w / 2; var cy = b.y + b.h / 2; var fl = b.flash > 0; var t = b.ph
	if x < -300 or x > VW + 300: return
	var hgt = 15 * T - (b.y + b.h); var k = clampf(1 - hgt / 400, 0.2, 1)
	ctx.fillStyle = rgba(0, 0, 0, 0.45 * k); ell(cx, 15 * T - 2, 70 * k, 9 * k)
	var closed = b.st in ["recover", "stagger", "swoop"]
	var op = 0.12 if closed else (1.0 if b.st in ["volley", "spiral", "rainW", "roar", "intro"] else 0.75)
	var flap = 0.0 if closed else sin(t * (7 if b.st == "hover" else 12)) * 14 * op
	var W = 62 * op + 6; var H = 72.0
	ctx.save()
	for sd in [-1, 1]:
		ctx.fillStyle = cc("#4a1410" if b.phase == 2 else "#3a1a14", fl)
		ctx.beginPath(); ctx.moveTo(cx, cy - H / 2 - 4); ctx.lineTo(cx + sd * (W + 8), cy - H / 2 - 4 - flap); ctx.lineTo(cx + sd * (W + 8), cy + H / 2 + 4 - flap); ctx.lineTo(cx, cy + H / 2 + 4); ctx.closePath(); ctx.fill()
		ctx.fillStyle = "#c9a24a"
		for cyy in [cy - H / 2 - 4 - flap, cy + H / 2 + 4 - flap]:
			ctx.beginPath(); ctx.moveTo(cx + sd * (W + 8), cyy); ctx.lineTo(cx + sd * (W - 4), cyy); ctx.lineTo(cx + sd * (W + 8), cyy + (12 if cyy < cy else -12)); ctx.fill()
	for sd in [-1, 1]:
		var pg = ctx.createLinearGradient(cx, 0, cx + sd * W, 0); pg.addColorStop(0, "#b8a47a"); pg.addColorStop(0.25, "#efe3c4"); pg.addColorStop(1, "#e2d3ae")
		ctx.fillStyle = "#ffffff" if fl else pg
		ctx.beginPath(); ctx.moveTo(cx, cy - H / 2); ctx.quadraticCurveTo(cx + sd * W * 0.5, cy - H / 2 - 6 - flap * 0.5, cx + sd * W, cy - H / 2 - flap); ctx.lineTo(cx + sd * W, cy + H / 2 - flap); ctx.quadraticCurveTo(cx + sd * W * 0.5, cy + H / 2 - 4 - flap * 0.5, cx, cy + H / 2); ctx.closePath(); ctx.fill()
		if op > 0.5:
			ctx.strokeStyle = rgba(42, 29, 18, 0.45); ctx.lineWidth = 1
			for i in range(6):
				var yy = cy - H / 2 + 12 + i * 10
				ctx.beginPath(); ctx.moveTo(cx + sd * 10, yy - flap * 0.2); ctx.lineTo(cx + sd * (W - 10) * (0.6 + hsh(i, sd + 3) * 0.4), yy - flap * (0.7 + 0.1 * i / 6.0)); ctx.stroke()
		if b.phase == 2 and not closed:
			ctx.save(); ctx.globalCompositeOperation = "lighter"; ctx.strokeStyle = rgba(255, 120, 40, 0.5 + 0.3 * sin(t * 9)); ctx.lineWidth = 3
			ctx.beginPath(); ctx.moveTo(cx + sd * W, cy - H / 2 - flap); ctx.lineTo(cx + sd * W, cy + H / 2 - flap); ctx.stroke(); ctx.restore()
	ctx.fillStyle = cc("#2a120e", fl); ctx.fillRect(cx - 5, cy - H / 2 - 6, 10, H + 12)
	ctx.fillStyle = "#c9a24a"
	for yy in [cy - H / 2 - 2, cy, cy + H / 2 - 2]: ctx.fillRect(cx - 6, yy - 2, 12, 4)
	if not closed:
		var ex = cx + clampf((P.x + P.w / 2 - b.x - b.w / 2) / 40, -8, 8); var ey = cy + clampf((P.y - b.y) / 60, -5, 5)
		var angr = b.st in ["volley", "spiral", "rainW", "swoopW"]
		ctx.fillStyle = "#1a1210"; ctx.beginPath(); ctx.moveTo(cx - 34, cy); ctx.quadraticCurveTo(cx, cy - 26, cx + 34, cy); ctx.quadraticCurveTo(cx, cy + 26, cx - 34, cy); ctx.fill()
		ctx.fillStyle = "#efe3c4"; ctx.beginPath(); ctx.moveTo(cx - 28, cy); ctx.quadraticCurveTo(cx, cy - 20, cx + 28, cy); ctx.quadraticCurveTo(cx, cy + 20, cx - 28, cy); ctx.fill()
		ctx.fillStyle = "#ff5a2a" if b.phase == 2 else "#7a5ae0"; circ(ex, ey, 10)
		ctx.fillStyle = "#0a0608"; ell(ex, ey, 3, 8)
		eye(ex, ey, 46 if angr else 28, rgba(255, 110, 50, 0.8) if b.phase == 2 else rgba(160, 120, 255, 0.75))
	else:
		ctx.strokeStyle = "#c9a24a"; ctx.lineWidth = 2; ctx.beginPath(); ctx.moveTo(cx - 12, cy); ctx.lineTo(cx + 12, cy); ctx.stroke()
	ctx.strokeStyle = "#8a6a2a"; ctx.lineWidth = 2; ctx.beginPath(); ctx.moveTo(cx, cy + H / 2 + 6); ctx.quadraticCurveTo(cx + sin(t * 3) * 10, cy + H / 2 + 22, cx + sin(t * 3 + 1) * 6, cy + H / 2 + 34); ctx.stroke()
	ctx.fillStyle = "#c9a24a"; circ(cx + sin(t * 3 + 1) * 6, cy + H / 2 + 36, 4)
	if b.st == "stagger": stunstars(cx, b.y - 20, t)
	if not closed and randf() < 0.15: burst(b.x + b.w / 2 + rnd(-W, W), cy + rnd(-30, 30), "#e2d3ae", 1, 40, 0.8, {"g": 60.0})
	ctx.restore()

func drawStatue(b) -> void:
	if b.st == "hidden" or (b.st == "vanish" and b.after != "") or b.st == "appear":
		var dx = b.dest - cam.x; var gy = 15 * T
		var k = (1 - clampf(b.stT / 0.55, 0, 1)) if b.st == "hidden" else (1.0 if b.st == "appear" else 0.3)
		ctx.save(); ctx.globalCompositeOperation = "lighter"; ctx.translate(dx, gy - 4); ctx.scale(1, 0.3); ctx.rotate(stateT * 3)
		ctx.strokeStyle = rgba(160, 220, 255, 0.3 + 0.6 * k); ctx.lineWidth = 4
		ctx.beginPath(); ctx.arc(0, 0, 60, 0, 7); ctx.stroke(); ctx.beginPath(); ctx.arc(0, 0, 44, 0, 7); ctx.stroke()
		for i in range(8):
			var a = i * PI / 4
			ctx.beginPath(); ctx.moveTo(cos(a) * 44, sin(a) * 44); ctx.lineTo(cos(a + 0.3) * 60, sin(a + 0.3) * 60); ctx.stroke()
		ctx.restore(); eye(dx, gy - 20, 50 + 40 * k, rgba(150, 210, 255, 0.5))
	var alpha = clampf(b.stT / 0.45, 0, 1) if b.st == "vanish" else (0.0 if b.st == "hidden" else ((1 - clampf(b.stT / 0.25, 0, 1)) if b.st == "appear" else 1.0))
	if alpha <= 0.01: return
	ctx.save(); ctx.globalAlpha = alpha
	drawStatueBody(b)
	ctx.restore()
	for i in range(5):
		var a = b.ph * 0.8 + i * 1.26; var rx = b.x + b.w / 2 - cam.x + cos(a) * 70; var ry = b.y + 60 + sin(a * 1.3) * 40
		ctx.fillStyle = rgba(140, 140, 134, 0.8 * alpha); ctx.fillRect(rx - 3, ry - 3, 6, 5)

func stone_grad(cx, y0, y1):
	var g = ctx.createLinearGradient(cx - 50, y0, cx + 50, y1); g.addColorStop(0, "#9a9a94"); g.addColorStop(0.5, "#74746f"); g.addColorStop(1, "#4a4a47"); return g
func drawStatueBody(b) -> void:
	var x = b.x - cam.x; var cx = x + b.w / 2; var fy = b.y + b.h; var y = b.y; var f = b.dir; var fl = b.flash > 0; var awake = b.st != "dormant"; var p2 = b.phase == 2
	if x < -300 or x > VW + 300: return
	ctx.save()
	ctx.fillStyle = cc("#5a5a56", fl); ctx.fillRect(cx - 52, fy - 14, 104, 14); ctx.fillStyle = "#6e6e6a"; ctx.fillRect(cx - 52, fy - 14, 104, 3)
	ctx.fillStyle = "#f4efe6" if fl else stone_grad(cx, y + 40, fy)
	ctx.beginPath(); ctx.moveTo(cx - 24, y + 46); ctx.quadraticCurveTo(cx - 40, y + 100, cx - 46, fy - 14); ctx.lineTo(cx + 46, fy - 14); ctx.quadraticCurveTo(cx + 40, y + 100, cx + 24, y + 46); ctx.closePath(); ctx.fill()
	ctx.strokeStyle = rgba(40, 40, 38, 0.5); ctx.lineWidth = 2
	for dx in [-26, -10, 8, 24]:
		ctx.beginPath(); ctx.moveTo(cx + dx * 0.6, y + 60); ctx.quadraticCurveTo(cx + dx, y + 100, cx + dx * 1.3, fy - 16); ctx.stroke()
	ctx.fillStyle = cc("#62625e", fl)
	for sd in [-1, 1]:
		ctx.beginPath(); ctx.moveTo(cx + sd * 18, y + 40); ctx.quadraticCurveTo(cx + sd * 60, y + 10, cx + sd * 56, y + 96); ctx.lineTo(cx + sd * 40, y + 80); ctx.lineTo(cx + sd * 46, y + 104); ctx.lineTo(cx + sd * 28, y + 84); ctx.closePath(); ctx.fill()
	ctx.fillStyle = "#f4efe6" if fl else stone_grad(cx, y + 20, y + 70); ell(cx, y + 52, 26, 18)
	ctx.fillStyle = cc("#82827c", fl); ctx.beginPath(); ctx.moveTo(cx - 20, y + 44); ctx.quadraticCurveTo(cx - 22, y + 6, cx + f * 4, y + 2); ctx.quadraticCurveTo(cx + 22, y + 6, cx + 20, y + 44); ctx.closePath(); ctx.fill()
	ctx.fillStyle = "#1a1a1a"; ell(cx + f * 3, y + 28, 11, 13)
	ctx.fillStyle = rgba(80, 100, 60, 0.7); ell(cx - 16, y + 12, 7, 3); ell(cx + 30, fy - 30, 9, 3)
	if awake:
		ctx.save(); ctx.globalCompositeOperation = "lighter"
		ctx.strokeStyle = rgba(255, 140, 60, 0.7 + 0.3 * sin(b.ph * 8)) if p2 else rgba(150, 210, 255, 0.55); ctx.lineWidth = 2.5 if p2 else 1.5
		ctx.beginPath(); ctx.moveTo(cx - 6, y + 46); ctx.lineTo(cx - 12, y + 70); ctx.lineTo(cx - 4, y + 88); ctx.lineTo(cx - 14, y + 120)
		ctx.moveTo(cx + 14, y + 60); ctx.lineTo(cx + 22, y + 90); ctx.lineTo(cx + 14, y + 112)
		if p2:
			ctx.moveTo(cx - 20, y + 30); ctx.lineTo(cx - 8, y + 18); ctx.moveTo(cx + 30, y + 100); ctx.lineTo(cx + 38, y + 128)
		ctx.stroke(); ctx.restore()
		var charging = b.st in ["beamW", "beamF", "smashW", "rocksW", "leapW"]
		eye(cx + f * 6, y + 27, 30 if charging else 16, rgba(255, 120, 50, 0.9) if p2 else rgba(160, 220, 255, 0.85), "#ffb08a" if p2 else "#dff4ff")
		eye(cx + f * 6 - 8 * f, y + 27, 22 if charging else 12, rgba(255, 120, 50, 0.7) if p2 else rgba(160, 220, 255, 0.6), "#ffb08a" if p2 else "#dff4ff")
	var orbY = ((15 * T - 81) if b.high else (15 * T - 19)) if (b.st == "beamW" or b.st == "beamF") else y + 70
	var ox = cx + f * 34
	ctx.strokeStyle = cc("#74746f", fl); ctx.lineWidth = 9; ctx.lineCap = "round"; ctx.beginPath(); ctx.moveTo(cx + f * 14, y + 50); ctx.lineTo(ox, orbY); ctx.stroke()
	ctx.fillStyle = cc("#8a8a84", fl); circ(ox, orbY, 10)
	if b.st == "beamW" or b.st == "beamF": eye(ox, orbY, 40, rgba(255, 190, 120, 0.85))
	var sx = cx - f * 16; var sy = y + 48; var ang = b.arm if f > 0 else PI - b.arm
	ctx.save(); ctx.translate(sx, sy); ctx.rotate(ang)
	ctx.fillStyle = cc("#5a5a56", fl); ctx.fillRect(-14, -5, 22, 10); ctx.fillRect(6, -16, 8, 32)
	var bl = ctx.createLinearGradient(0, -8, 0, 8); bl.addColorStop(0, "#b0b0aa"); bl.addColorStop(1, "#5e5e5a")
	ctx.fillStyle = "#ffffff" if fl else bl; ctx.beginPath(); ctx.moveTo(14, -8); ctx.lineTo(118, -6); ctx.lineTo(132, 0); ctx.lineTo(118, 6); ctx.lineTo(14, 8); ctx.closePath(); ctx.fill()
	ctx.fillStyle = "#3a3a38"; ctx.fillRect(60, -8, 6, 4); ctx.fillRect(90, 4, 5, 4)
	ctx.restore()
	if b.st == "stagger": stunstars(cx, y - 18, b.ph)
	ctx.restore()

func drawShots() -> void:
	for s in shots:
		var x = s.x - cam.x
		if s.k == "ring":
			ctx.save(); ctx.globalCompositeOperation = "lighter"
			var a = clampf(s.life, 0, 1)
			ctx.strokeStyle = rgba(255, 200, 120, 0.75 * a); ctx.lineWidth = 10; ctx.beginPath(); ctx.arc(s.cx - cam.x, s.cy, s.r, 0, 7); ctx.stroke()
			ctx.strokeStyle = rgba(255, 240, 200, 0.9 * a); ctx.lineWidth = 3; ctx.beginPath(); ctx.arc(s.cx - cam.x, s.cy, s.r, 0, 7); ctx.stroke()
			ctx.strokeStyle = rgba(255, 170, 80, 0.3 * a); ctx.lineWidth = 4; ctx.beginPath(); ctx.arc(s.cx - cam.x, s.cy, s.r - 22, 0, 7); ctx.stroke()
			ctx.restore(); continue
		if s.k == "glyph":
			var gx = s.cx - cam.x; var gyy = s.cy
			if s.delay > 0:
				var k = 1 - clampf(s.delay / 1.0, 0, 1); var rot = stateT * 2 + s.seed
				ctx.save(); ctx.globalCompositeOperation = "lighter"; ctx.translate(gx, gyy); ctx.rotate(rot)
				ctx.strokeStyle = rgba(180, 140, 255, 0.3 + 0.5 * k); ctx.lineWidth = 2
				ctx.beginPath(); ctx.arc(0, 0, 30, 0, 7); ctx.stroke(); ctx.beginPath(); ctx.arc(0, 0, maxf(0.5, 30 * k), 0, 7); ctx.stroke()
				for i in range(6):
					var a2 = i * PI / 3
					ctx.beginPath(); ctx.moveTo(cos(a2) * 18, sin(a2) * 18); ctx.lineTo(cos(a2 + 1.2) * 26, sin(a2 + 1.2) * 26); ctx.stroke()
				ctx.restore(); eye(gx, gyy, 20 + 20 * k, rgba(170, 130, 255, 0.5))
			else:
				ctx.save(); ctx.globalCompositeOperation = "lighter"
				glowAt(gx, gyy, 44, rgba(190, 140, 255, 0.85)); glowAt(gx, gyy, 20, rgba(255, 240, 255, 0.95)); ctx.restore()
				eye(gx, gyy, 70, rgba(170, 120, 255, 0.6))
			continue
		if s.k == "spike":
			var sx2 = x + s.w / 2
			if s.delay > 0:
				var k2 = 1 - clampf(s.delay / 0.6, 0, 1)
				ctx.save(); ctx.globalCompositeOperation = "lighter"; ctx.strokeStyle = rgba(160, 220, 255, 0.25 + 0.6 * k2); ctx.lineWidth = 2
				ctx.beginPath(); ctx.moveTo(sx2 - 16, s.gy - 2); ctx.lineTo(sx2 - 4, s.gy - 6); ctx.lineTo(sx2 + 3, s.gy - 1); ctx.lineTo(sx2 + 16, s.gy - 5); ctx.stroke(); ctx.restore()
				if randf() < 0.2: burst(s.x + s.w / 2 + rnd(-10, 10), s.gy - 2, "#8a8a86", 1, 60, 0.4, {"g": 300.0})
			else:
				var grow = clampf((0.42 - s.life) / 0.08, 0, 1); var hgt = s.h * (s.life / 0.12 if s.life < 0.12 else grow)
				var g = ctx.createLinearGradient(sx2 - 14, 0, sx2 + 14, 0); g.addColorStop(0, "#5e5e5a"); g.addColorStop(0.5, "#b0b0aa"); g.addColorStop(1, "#4a4a47")
				ctx.fillStyle = g; ctx.beginPath(); ctx.moveTo(sx2 - 15, s.gy); ctx.lineTo(sx2 - 4, s.gy - hgt); ctx.lineTo(sx2 + 3, s.gy - hgt * 0.92); ctx.lineTo(sx2 + 15, s.gy); ctx.closePath(); ctx.fill()
				ctx.strokeStyle = rgba(160, 220, 255, 0.6); ctx.lineWidth = 1.5; ctx.beginPath(); ctx.moveTo(sx2 - 2, s.gy - 6); ctx.lineTo(sx2 - 1, s.gy - hgt * 0.7); ctx.stroke()
			continue
		if s.k == "shard":
			ctx.save(); ctx.translate(x + s.w / 2, s.y + s.h / 2); ctx.rotate(s.ang if s.orbit else atan2(s.vy, s.vx))
			ctx.fillStyle = "#cfe8ff"; ctx.beginPath(); ctx.moveTo(12, 0); ctx.lineTo(0, -6); ctx.lineTo(-10, 0); ctx.lineTo(0, 6); ctx.closePath(); ctx.fill()
			ctx.fillStyle = "#7a9ab8"; ctx.beginPath(); ctx.moveTo(12, 0); ctx.lineTo(0, 6); ctx.lineTo(-10, 0); ctx.closePath(); ctx.fill()
			ctx.restore(); eye(x + s.w / 2, s.y + s.h / 2, 22, rgba(160, 220, 255, 0.6))
			continue
		if s.k == "beam":
			var cy = s.y + s.h / 2
			if s.delay > 0:
				var pulse = 0.35 + 0.35 * absf(sin(stateT * 14))
				ctx.strokeStyle = rgba(255, 120, 80, pulse); ctx.lineWidth = 3
				var dx0 = x; var off = fposmod(stateT * 120, 24.0)
				var xx = dx0 - off
				while xx < dx0 + s.w:
					var xa = maxf(xx, dx0); var xb = minf(xx + 14, dx0 + s.w)
					if xb > xa:
						ctx.beginPath(); ctx.moveTo(xa, cy); ctx.lineTo(xb, cy); ctx.stroke()
					xx += 24
				txt("▼" if s.high else "▲", s.from - cam.x + s.dir * 60, cy + (-26 if s.high else 26), 18, rgba(255, 150, 110, pulse + 0.2))
			else:
				ctx.save(); ctx.globalCompositeOperation = "lighter"
				var g2 = ctx.createLinearGradient(0, s.y - 10, 0, s.y + s.h + 10); g2.addColorStop(0, rgba(255, 170, 90, 0)); g2.addColorStop(0.5, rgba(255, 220, 170, 0.95)); g2.addColorStop(1, rgba(255, 170, 90, 0))
				ctx.fillStyle = g2; ctx.fillRect(x, s.y - 10, s.w, s.h + 20); ctx.fillStyle = "#fff8e8"; ctx.fillRect(x, cy - 2, s.w, 4); ctx.restore()
				for i in range(6): eye(x + s.w * (i + 0.5) / 6, cy, 60, rgba(255, 170, 90, 0.35))
			continue
		if s.k == "drop" or s.k == "rock":
			if s.delay > 0:
				var k3 = 1 - clampf(s.delay / 1.0, 0, 1)
				ctx.fillStyle = rgba(0, 0, 0, 0.25 + 0.4 * k3) if s.k == "rock" else rgba(20, 16, 48, 0.25 + 0.4 * k3)
				ell(x + s.w / 2, s.gy - 2, (22 if s.k == "rock" else 12) * (0.5 + k3 * 0.6), 5)
				if s.k == "drop":
					ctx.fillStyle = "#1a1430"; inkDrop(x + s.w / 2, s.y + 6 + k3 * 6, 3 + k3 * 4); ctx.fill()
				else:
					ctx.fillStyle = rgba(160, 160, 150, 0.6)
					for i in range(3): ctx.fillRect(x + 5 + i * 9, s.y + fposmod(stateT * 90 + i * 17, 40.0), 3, 3)
				continue
			if s.k == "drop":
				ctx.fillStyle = "#1a1430"; inkDrop(x + s.w / 2, s.y + s.h / 2, 7); ctx.fill(); ctx.fillStyle = rgba(180, 170, 255, 0.5); circ(x + s.w / 2 - 2, s.y + s.h / 2, 2)
			else:
				ctx.save(); ctx.translate(x + s.w / 2, s.y + s.h / 2); ctx.rotate(s.rot + s.vy * 0.002)
				ctx.fillStyle = "#7a7a76"; ctx.beginPath(); ctx.moveTo(-15, -6); ctx.lineTo(-6, -15); ctx.lineTo(10, -13); ctx.lineTo(15, 2); ctx.lineTo(6, 15); ctx.lineTo(-11, 12); ctx.closePath(); ctx.fill()
				ctx.fillStyle = "#9a9a94"; ctx.beginPath(); ctx.moveTo(-6, -15); ctx.lineTo(10, -13); ctx.lineTo(2, -4); ctx.closePath(); ctx.fill()
				ctx.restore()
			continue
		if s.k == "page":
			ctx.save(); ctx.translate(x + s.w / 2, s.y + s.h / 2); ctx.rotate(s.rot); ctx.scale(1, 0.6 + 0.4 * absf(sin(s.rot)))
			ctx.fillStyle = "#efe3c4"; ctx.fillRect(-9, -7, 18, 14); ctx.strokeStyle = rgba(42, 29, 18, 0.6); ctx.lineWidth = 1
			for i in range(3):
				ctx.beginPath(); ctx.moveTo(-6, -3 + i * 3.5); ctx.lineTo(6, -3 + i * 3.5); ctx.stroke()
			ctx.restore(); eye(x + s.w / 2, s.y + s.h / 2, 16, rgba(200, 180, 255, 0.4))
			continue
		if s.k == "arrow":
			ctx.save(); ctx.translate(x + s.w / 2, s.y + s.h / 2); ctx.rotate(atan2(s.vy, s.vx))
			ctx.strokeStyle = "#a89a80"; ctx.lineWidth = 2; ctx.beginPath(); ctx.moveTo(-14, 0); ctx.lineTo(12, 0); ctx.stroke()
			ctx.fillStyle = "#d0d4dc"; ctx.beginPath(); ctx.moveTo(16, 0); ctx.lineTo(10, -3); ctx.lineTo(10, 3); ctx.fill()
			ctx.fillStyle = "#6a3a2a"; ctx.fillRect(-15, -3, 5, 6)
			ctx.restore()
		else:
			if classic:  # the new mode draws these as fire, after the lighting (see drawWaves)
				ctx.save(); ctx.globalCompositeOperation = "lighter"
				ctx.glowE(x + s.w / 2, s.y + s.h - 14, 50, 50, rgba(255, 170, 90, 0.9)); ctx.restore()
			eye(x + s.w / 2, s.y + s.h - 10, 80, rgba(255, 140, 60, 0.5))

# ===================================================================== lighting
var lights_n := 0
var lights_arr := PackedVector4Array()
var lights_col: Array = []
func addlight(x, y, rad, a, c) -> void:
	if x < -rad or x > VW + rad: return
	if lights_n >= 160: return
	lights_arr.append(Vector4(x, y, rad, a)); lights_col.append(c); lights_n += 1
func lighting() -> void:
	var arr = lights_arr.duplicate()
	while arr.size() < 160: arr.append(Vector4(0, 0, 1, 0))
	light_material.set_shader_parameter("lights", arr)
	light_material.set_shader_parameter("n", lights_n)
	cvW.shader_rect(light_material.get_rid(), Rect2(0, 0, VW, VH))
	ctx.save(); ctx.globalCompositeOperation = "lighter"
	for i in range(lights_n):
		if lights_col[i] != null:
			var L = lights_arr[i]
			glowAt(L.x, L.y, L.z * 0.6, lights_col[i])
	ctx.restore()

# ===================================================================== HUD
func playerMsg() -> void:
	if P.msg == null or P.msg.time <= 0: return
	P.msg.time -= 1.0 / 60.0
	ctx.save(); ctx.globalAlpha = clampf(P.msg.time * 2, 0, 1)
	txt(P.msg.t, P.x + P.w / 2 - cam.x, P.y - 34 - (1.4 - P.msg.time) * 18, 20, "#ff9a6a", "center", 1)
	ctx.restore()

func hud() -> void:
	var hpk = clampf(P.hp / P.maxHp, 0, 1); var low = hpk < 0.3
	if P.char == "tint":
		var cx0 = 58.0; var baseY = 136.0; var bw = 58.0; var bh = 56.0; var top0 = baseY - bh; var inH = bh - 8
		var inkTop = baseY - 4 - inH * hpk; var ghostTop = baseY - 4 - inH * clampf(P.ghost / P.maxHp, 0, 1)
		ctx.fillStyle = rgba(0, 0, 0, 0.45); ell(cx0 + 3, baseY + 3, 34, 5)
		var jar = func():
			ctx.beginPath(); ctx.moveTo(cx0 - 13, top0 - 6); ctx.lineTo(cx0 - 13, top0); ctx.quadraticCurveTo(cx0 - bw / 2, top0 + 2, cx0 - bw / 2, top0 + 16); ctx.lineTo(cx0 - bw / 2, baseY - 8); ctx.quadraticCurveTo(cx0 - bw / 2, baseY, cx0 - bw / 2 + 8, baseY)
			ctx.lineTo(cx0 + bw / 2 - 8, baseY); ctx.quadraticCurveTo(cx0 + bw / 2, baseY, cx0 + bw / 2, baseY - 8); ctx.lineTo(cx0 + bw / 2, top0 + 16); ctx.quadraticCurveTo(cx0 + bw / 2, top0 + 2, cx0 + 13, top0); ctx.lineTo(cx0 + 13, top0 - 6); ctx.closePath()
		jar.call(); ctx.fillStyle = rgba(28, 30, 40, 0.55); ctx.fill()
		ctx.save(); jar.call(); ctx.clip()
		if ghostTop < inkTop:
			ctx.fillStyle = rgba(150, 150, 200, 0.25); ctx.fillRect(cx0 - bw / 2, ghostTop, bw, inkTop - ghostTop)
		if P.hp > 0:
			var ig = ctx.createLinearGradient(0, inkTop, 0, baseY)
			if low:
				ig.addColorStop(0, "#a02840"); ig.addColorStop(1, "#2a0610")
			else:
				ig.addColorStop(0, "#2a2a70"); ig.addColorStop(1, "#0a0a1e")
			ctx.fillStyle = ig; ctx.beginPath(); ctx.moveTo(cx0 - bw / 2, baseY)
			var xx = -bw / 2
			while xx <= bw / 2:
				ctx.lineTo(cx0 + xx, inkTop + sin(xx * 0.2 + stateT * 3) * 1.2); xx += 3
			ctx.lineTo(cx0 + bw / 2, baseY); ctx.closePath(); ctx.fill()
			ctx.fillStyle = rgba(170, 170, 230, 0.35); ctx.fillRect(cx0 - bw / 2, inkTop - 1, bw, 1.5)
		ctx.fillStyle = rgba(255, 255, 255, 0.18); ctx.fillRect(cx0 - bw / 2 + 5, top0 + 14, 4, bh - 24)
		ctx.restore()
		jar.call(); ctx.strokeStyle = rgba(220, 228, 240, 0.5); ctx.lineWidth = 1.6; ctx.stroke()
		ctx.fillStyle = "#18161a"; ctx.beginPath(); ctx.roundRect(cx0 - 15, top0 - 15, 30, 11, 2); ctx.fill()
		ctx.strokeStyle = "#3a3640"; ctx.lineWidth = 1
		for k in range(6):
			ctx.beginPath(); ctx.moveTo(cx0 - 12 + k * 5, top0 - 14); ctx.lineTo(cx0 - 12 + k * 5, top0 - 5); ctx.stroke()
	else:
		var cx0 = 58.0; var baseY = 140.0; var cw = 26.0; var maxH = 96.0
		var ch = maxf(2.0, maxH * hpk); var gh = maxH * clampf(P.ghost / P.maxHp, 0, 1); var top = baseY - ch
		glowAt(cx0, top - 14, 40 + 60 * hpk, rgba(255, 170, 70, 0.08 + 0.22 * hpk))
		var gold2 = func(y0, y1):
			var g = ctx.createLinearGradient(0, y0, 0, y1); g.addColorStop(0, "#fff1b8"); g.addColorStop(0.4, "#d9a940"); g.addColorStop(1, "#5a3a10"); return g
		ctx.fillStyle = gold2.call(baseY + 8, baseY + 20); ell(cx0, baseY + 14, 24, 6)
		ctx.fillStyle = "#a8802c"; ctx.fillRect(cx0 - 5, baseY + 4, 10, 10)
		ctx.fillStyle = gold2.call(baseY - 2, baseY + 8); ell(cx0, baseY + 3, 32, 7)
		ctx.strokeStyle = "#d9a940"; ctx.lineWidth = 3; ctx.beginPath(); ctx.arc(cx0 + 38, baseY + 3, 7, 0, 7); ctx.stroke()
		ctx.fillStyle = "#efe5c8"; ell(cx0, baseY + 1, 15 + 13 * (1 - hpk), 4)
		if gh > ch:
			ctx.fillStyle = rgba(244, 236, 214, 0.3); ctx.fillRect(cx0 - cw / 2, baseY - gh, cw, gh - ch)
		var wg2 = ctx.createLinearGradient(cx0 - cw / 2, 0, cx0 + cw / 2, 0); wg2.addColorStop(0, "#bba67a"); wg2.addColorStop(0.4, "#f6efdb"); wg2.addColorStop(1, "#9c8a60")
		ctx.fillStyle = "#e8c9b0" if low else wg2; ctx.fillRect(cx0 - cw / 2, top, cw, baseY - top + 6)
		ctx.fillStyle = gold2.call(baseY - 2, baseY + 11); ctx.beginPath(); ctx.moveTo(cx0 - 32, baseY + 3)  # front lip of the holder
		ctx.quadraticCurveTo(cx0, baseY - 3, cx0 + 32, baseY + 3); ctx.ellipse(cx0, baseY + 3, 32, 7, 0, 0, PI); ctx.closePath(); ctx.fill()
		ctx.strokeStyle = "#fff1b8"; ctx.lineWidth = 1.5; ctx.beginPath(); ctx.moveTo(cx0 - 31, baseY + 3); ctx.quadraticCurveTo(cx0, baseY - 3, cx0 + 31, baseY + 3); ctx.stroke()
		ctx.fillStyle = "#fbf6e8"; ell(cx0, top, cw / 2, 3.5)
		ctx.fillStyle = "#e6dcc0"; ell(cx0, top + 0.5, cw / 2 - 4, 2)
		ctx.fillStyle = "#f6efdb"
		for k in range(4):
			var dx = cx0 - cw / 2 + 3 + k * 7; var ln = minf(baseY - top - 2, 6 + hsh(k, 4) * 10 + (1 - hpk) * 22)
			ctx.beginPath(); ctx.roundRect(dx, top, 3.5, ln, 1.8); ctx.fill(); circ(dx + 1.75, top + ln, 2.2)
		ctx.strokeStyle = "#1a1210"; ctx.lineWidth = 2; ctx.beginPath(); ctx.moveTo(cx0, top - 1); ctx.quadraticCurveTo(cx0 + 1, top - 5, cx0 + 0.5, top - 8); ctx.stroke()
		if P.hp > 0:
			var flick = (0.6 + 0.4 * absf(sin(stateT * 17))) if low else 1.0
			var fh2 = (8 + 26 * hpk + sin(stateT * 13) * 1.6) * flick; var fw = 3 + 4 * hpk; var fb = top - 8
			glowAt(cx0, fb - fh2 * 0.4, 18 + 30 * hpk, rgba(255, 180, 80, 0.55 * flick))
			for fl2 in [[fw, fh2, "#ff4a2a" if low else "#ff8a2a"], [fw * 0.65, fh2 * 0.7, "#ff9a5a" if low else "#ffd166"], [fw * 0.35, fh2 * 0.42, "#fff6d8"]]:
				var w = fl2[0]; var h = fl2[1]
				ctx.fillStyle = fl2[2]; ctx.beginPath(); ctx.moveTo(cx0 - w, fb); ctx.quadraticCurveTo(cx0 - w * 1.2, fb - h * 0.55, cx0 + sin(stateT * 4) * 1.5, fb - h); ctx.quadraticCurveTo(cx0 + w * 1.2, fb - h * 0.55, cx0 + w, fb); ctx.arc(cx0, fb, w, 0, PI); ctx.fill()
			if not low:
				ctx.fillStyle = rgba(120, 170, 255, 0.6); ell(cx0, fb + 1, fw * 0.6, 2)
		if hpk < 0.35:
			for k in range(5):
				var ph = fposmod(stateT * 0.5 + k / 5.0, 1.0); var sy2 = top - 14 - ph * 60; var sx2 = cx0 + sin(ph * 7 + k) * 7
				ctx.fillStyle = rgba(170, 165, 160, (1 - ph) * 0.3 * (1 - hpk / 0.35)); circ(sx2, sy2, 3 + ph * 8)
	var tx = 118.0; var ty = 28.0; var th = 6.0
	var sx = tx + 4; var sy = ty + th + 16; var sw = P.maxSt * 2.4; var sk = clampf(P.st / P.maxSt, 0, 1)
	ctx.save(); ctx.globalAlpha = 0.25; rough(sx, sy - 3, sw, 6, 77, 1.5); ctx.fillStyle = "#d8ccb0"; ctx.fill(); ctx.restore()
	if sk > 0:
		rough(sx, sy - 4, sw * sk, 8, 31, 1.8); ctx.fillStyle = "#c9603a" if P.st < 20 else "#d9b05a"; ctx.fill()
		var nx = sx + sw * sk
		ctx.fillStyle = "#efe3c4"; ctx.beginPath(); ctx.moveTo(nx + 10, sy); ctx.lineTo(nx - 2, sy - 6); ctx.lineTo(nx - 2, sy + 6); ctx.closePath(); ctx.fill()
		ctx.strokeStyle = "#2a1d12"; ctx.lineWidth = 1; ctx.beginPath(); ctx.moveTo(nx + 9, sy); ctx.lineTo(nx, sy); ctx.stroke()
	if P.stBlink > 0:
		# not enough stamina for the ability: flash the bar red and mark the required amount
		var on = fposmod(P.stBlink * 3.5, 1.0) < 0.55
		var fade = clampf(P.stBlink / 0.3, 0, 1)
		if on:
			ctx.save(); ctx.globalAlpha = 0.6 * fade; rough(sx, sy - 5, sw, 10, 31, 1.8); ctx.fillStyle = "#d8281c"; ctx.fill(); ctx.restore()
		ctx.save(); ctx.globalAlpha = fade; ctx.fillStyle = "#ff5a3a"; ctx.fillRect(sx + sw * AB_COST - 1, sy - 8, 2.5, 16); ctx.restore()
	for i in range(P.maxFlasks): vial(tx + 12 + i * 26, sy + 30, i < P.flasks, 0.85)
	inkTxt("E", tx + 12 + P.maxFlasks * 26 + 6, sy + 33, 15, "#8a7a5a", "left")
	abilityIcon(tx + 12 + P.maxFlasks * 26 + 44, sy + 30)
	parchment(VW - 214, 16, 190, 58, 5)
	inkTxt(playerName, VW - 119, 36, 19, INK, "center", 1)
	inkTxt("Prolog" if level == TUTORIAL else ("Duell  ·  Runde %d" % duel.roundNo if level == ARENA else "%s  ·  Kapitel %s" % [fmt(time), ROMAN[level]]), VW - 119, 58, 15, "#5a4632")
	drawCharges(122.0, 104.0)
	if not bossDead and boss.st != "dormant":
		var w = 720.0; var bx = (VW - w) / 2; var by = VH - 52.0; var k = clampf(boss.hp / boss.maxHp, 0, 1)
		ctx.setfont(18); ctx.spacing = 1.0
		var pw = maxf(360.0, ctx.measure(BOSSDEF[boss.kind].name) + 56); ctx.spacing = 0.0
		var px = (VW - pw) / 2
		ctx.fillStyle = brass(px, px + pw); ctx.beginPath(); ctx.roundRect(px, by - 44, pw, 30, 4); ctx.fill()
		ctx.strokeStyle = "#3a2810"; ctx.lineWidth = 2; ctx.stroke()
		ctx.fillStyle = "#3a2810"
		for rx in [px + 8, px + pw - 8]: circ(rx, by - 29, 2.5)
		inkTxt(BOSSDEF[boss.kind].name, VW / 2, by - 28, 18, "#2a1a08", "center", 1)
		ctx.fillStyle = "#16120f"; ctx.fillRect(bx, by, w, 16)
		ctx.save(); ctx.beginPath(); ctx.rect(bx + 2, by + 2, w - 4, 12); ctx.clip()
		ctx.fillStyle = rgba(201, 162, 74, 0.45); ctx.fillRect(bx + 2, by + 2, (w - 4) * clampf(boss.ghost / boss.maxHp, 0, 1), 12)
		var bg = ctx.createLinearGradient(0, by, 0, by + 16); bg.addColorStop(0, "#d8642a" if boss.phase == 2 else "#a3301c"); bg.addColorStop(1, "#3a0e08")
		ctx.fillStyle = bg; ctx.fillRect(bx + 2, by + 2, (w - 4) * k, 12)
		ctx.strokeStyle = rgba(0, 0, 0, 0.45); ctx.lineWidth = 1; ctx.beginPath()
		for i in range(1, 12):
			var cx = bx + w * i / 12
			ctx.moveTo(cx, by + 2); ctx.lineTo(cx + 4, by + 8); ctx.lineTo(cx - 2, by + 14)
		ctx.stroke(); ctx.restore()
		ctx.strokeStyle = brass(bx, bx + w); ctx.lineWidth = 2; ctx.strokeRect(bx, by, w, 16)
		var sw2 = sin(stateT * 40) * 0.5 if boss.flash > 0 else sin(stateT * 2) * 0.08
		ctx.save(); ctx.translate(bx - 22, by - 6); ctx.rotate(sw2)
		ctx.fillStyle = brass(-14, 14); ctx.beginPath(); ctx.moveTo(-12, 24); ctx.quadraticCurveTo(-10, 4, 0, 2); ctx.quadraticCurveTo(10, 4, 12, 24); ctx.closePath(); ctx.fill()
		ctx.fillStyle = "#3a2810"; ctx.fillRect(-13, 22, 26, 3); circ(0, 27, 3); ctx.fillRect(-2, -2, 4, 5)
		ctx.restore()
	if time < 12 and level != TUTORIAL:
		parchment(VW / 2 - 500, VH - 128, 1000, 36, 13, 0.85)
		inkTxt("A/D laufen · LEERTASTE springen · Maus zielt · Klick schlagen · K Spezial · Q Fähigkeit · SHIFT Dash · E heilen", VW / 2, VH - 110, 16, INK)

func abilityIcon(x, y) -> void:
	var knight = P.char != "tint"
	var r = 15.0
	if P.abDeny > 0: x += sin(stateT * 70) * 3 * (P.abDeny / 0.4)
	var charging = P.act != null and P.act.type == "charge"
	var ready = P.abCd <= 0 and not charging
	var col = rgba(255, 120, 40) if knight else rgba(110, 140, 255)
	if ready:
		ctx.save(); ctx.globalCompositeOperation = "lighter"; glowAt(x, y, 30, Color(col.r, col.g, col.b, 0.22 + sin(stateT * 3) * 0.06)); ctx.restore()
	ctx.fillStyle = rgba(10, 8, 14, 0.8); circ(x, y, r)
	ctx.save(); ctx.globalAlpha = 1.0 if (ready or P.buffT > 0 or charging) else 0.45
	if knight:
		for fl in [[7.0, 15.0, "#ff6a1a"], [4.5, 10.0, "#ffb347"], [2.4, 6.0, "#fff0c0"]]:
			var w = fl[0]; var h = fl[1]; var by = y + 7
			ctx.fillStyle = fl[2]; ctx.beginPath(); ctx.moveTo(x - w, by); ctx.quadraticCurveTo(x - w * 1.1, by - h * 0.55, x + sin(stateT * 6) * 1.2, by - h); ctx.quadraticCurveTo(x + w * 1.1, by - h * 0.55, x + w, by); ctx.arc(x, by, w, 0, PI); ctx.fill()
	else:
		ctx.fillStyle = "#1a2350"; inkDrop(x, y + 2, 6.5); ctx.fill()
		ctx.fillStyle = rgba(150, 175, 255, 0.85); circ(x + 2.2, y + 1, 1.6)
	ctx.restore()
	ctx.strokeStyle = "#8a6a2a"; ctx.lineWidth = 2; ctx.beginPath(); ctx.arc(x, y, r, 0, TAU); ctx.stroke()
	if charging:
		ctx.strokeStyle = col; ctx.lineWidth = 3; ctx.beginPath(); ctx.arc(x, y, r + 3, -PI / 2, -PI / 2 + TAU * clampf(P.act.t / P.act.dur, 0, 1)); ctx.stroke()
	elif P.buffT > 0:
		ctx.save(); ctx.globalCompositeOperation = "lighter"; glowAt(x, y, 34, Color(col.r, col.g, col.b, 0.35)); ctx.restore()
		ctx.strokeStyle = col; ctx.lineWidth = 3; ctx.beginPath(); ctx.arc(x, y, r + 3, -PI / 2, -PI / 2 + TAU * (P.buffT / AB_DUR)); ctx.stroke()
	elif P.abCd > 0:
		ctx.fillStyle = rgba(0, 0, 0, 0.55); ctx.beginPath(); ctx.moveTo(x, y); ctx.arc(x, y, r - 1, -PI / 2, -PI / 2 + TAU * (P.abCd / AB_CD)); ctx.closePath(); ctx.fill()
		txt(str(ceili(P.abCd)), x, y + 1, 14, "#efe3c4")
	inkTxt("Q", x + r + 8, y + 3, 15, "#8a7a5a", "left")

func starPath(x, y, r) -> void:
	ctx.beginPath()
	for i in range(8):
		var a = -PI / 2 + i * PI / 4
		var d = r if i % 2 == 0 else r * 0.36
		if i == 0: ctx.moveTo(x + cos(a) * d, y + sin(a) * d)
		else: ctx.lineTo(x + cos(a) * d, y + sin(a) * d)
	ctx.closePath()
# mana as a bar in the style of the stamina stroke: one segment per possible strong attack
func drawCharges(x, y) -> void:
	var n = maxCharges(); var w = 240.0; var gap = 7.0
	var seg = (w - gap * (n - 1)) / n
	var flash = P.manaFlash > 0 and int(P.manaFlash * 10) % 2 == 0
	for i in range(n):
		var sx = x + i * (seg + gap)
		rough(sx - 2, y - 2, seg + 4, 14, 90 + i, 1.4); ctx.fillStyle = "#c9603a" if flash else rgba(10, 12, 24, 0.85); ctx.fill()
		ctx.strokeStyle = "#e0764a" if flash else rgba(217, 190, 140, 0.55); ctx.lineWidth = 1.2; ctx.stroke()
		if i < P.mana:
			rough(sx, y, seg, 10, 41 + i * 3, 1.5)
			var g = ctx.createLinearGradient(0, y, 0, y + 10); g.addColorStop(0, "#a8e4ff"); g.addColorStop(1, "#2a62d0")
			ctx.fillStyle = g; ctx.fill()
			ctx.fillStyle = rgba(240, 250, 255, 0.8); ctx.fillRect(sx + 5, y + 2, seg - 10, 1.5)
		else:
			ctx.save(); ctx.globalAlpha = 0.18; rough(sx, y + 2, seg, 6, 41 + i * 3, 1.2); ctx.fillStyle = "#9fc4ff"; ctx.fill(); ctx.restore()
	if P.mana > 0: glowAt(x + P.mana * (seg + gap) - gap, y + 5, 18, rgba(90, 180, 255, 0.4))

func tongue(x, base, w, h, lean, col) -> void:
	ctx.beginPath(); ctx.moveTo(x - w, base)
	ctx.quadraticCurveTo(x - w * 1.2, base - h * 0.55, x + lean, base - h)
	ctx.quadraticCurveTo(x + w * 1.2, base - h * 0.55, x + w, base)
	ctx.arc(x, base, w, 0, PI); ctx.fillStyle = col; ctx.fill()
func flames(x, base, size, t, alpha) -> void:
	tongue(x, base, size, size * 3.0, sin(t * 17) * size * 0.5, rgba(255, 80, 20, 0.55 * alpha))
	tongue(x, base, size * 0.72, size * 2.2, sin(t * 21 + 1) * size * 0.4, rgba(255, 140, 40, 0.8 * alpha))
	tongue(x, base, size * 0.42, size * 1.3, sin(t * 26 + 2) * size * 0.25, rgba(255, 220, 120, 0.9 * alpha))
# the floor fire of Morgrim's slam: a burning front with a short trail dying out behind it
func drawWaves() -> void:
	if classic: return
	ctx.save(); ctx.globalCompositeOperation = "lighter"
	for s in shots:
		if s.k != "wave": continue
		var d = signf(s.vx); var mid = s.x + s.w / 2; var base = s.y + s.h - 6
		var x = mid - cam.x
		if x < -200 or x > VW + 200: continue
		var al = clampf(s.life / 0.3, 0, 1)
		for k in range(5, 0, -1):
			var tx = mid - d * k * 24.0
			if (tx - s.from) * d < 0: continue  # nothing burns behind the point of impact
			flames(tx - cam.x, base, 11.0 - k * 1.5, stateT + k * 1.7, al * (1.0 - k * 0.15))
		glowAt(x, base - 12, 62, rgba(255, 120, 30, 0.5 * al))
		ctx.fillStyle = rgba(255, 150, 50, 0.55 * al); ctx.fillRect(x - 24, base + 2, 48, 4)
		flames(x - d * 9, base, 13.0, stateT * 1.1 + 2.0, al)
		flames(x + d * 7, base, 17.0, stateT * 1.3, al)
	ctx.restore()

func drawBlasts() -> void:
	ctx.save(); ctx.globalCompositeOperation = "lighter"
	for f in blasts:
		if f.delay > 0: continue
		var al = clampf(f.t / 0.35, 0, 1); var grow = clampf((0.6 - f.t) / 0.12, 0.35, 1.0)
		var x = f.p.x - cam.x
		glowAt(x, f.p.y, 95 * grow, rgba(255, 130, 40, 0.55 * al))
		for k in [[-34, 20.0], [0, 34.0], [32, 22.0]]:
			flames(x + k[0] * grow, f.p.y + 24, k[1] * grow, stateT + k[0], al)
	var all = enemies + [boss] if not bossDead else enemies
	for e in all:
		if e.burn > 0:
			for i in range(3):
				flames(e.x - cam.x + e.w * (0.2 + 0.3 * i), e.y + e.h * (0.75 - 0.18 * (i % 2)), minf(e.w * 0.14, 12.0), stateT + i, clampf(e.burn, 0, 1))
	var A = P.act
	if state == "play" and CH().element == "fire" and A != null and A.type == "atk" and A.heavy and A.t < A.wind:  # charging: the blade catches fire
		var s = shoulder()
		var o = Vector2(s.x - cam.x, s.y)
		var tip = o + Vector2(cos(P.swAng), sin(P.swAng)) * 78.0
		for i in range(3):
			var q = o.lerp(tip, 0.4 + 0.3 * i)
			flames(q.x, q.y + 4, 5 + 3.0 * i, stateT + i, A.t / A.wind)
		glowAt(tip.x, tip.y, 55, rgba(255, 130, 40, 0.7 * A.t / A.wind))
	ctx.restore()

# a fat brush stroke: violet rim, black ink core, dry bristle streaks, splatter and a heavy head
func drawStrokes() -> void:
	for k in strokes:
		var al = 1.0 if not k.done else clampf(k.t / 0.45, 0, 1)
		var o = Vector2(k.o.x - cam.x, k.o.y); var side = k.dir.orthogonal()
		var n = maxi(2, ceili(k.len / 26.0))
		var mids = []; var halves = []
		for i in range(n + 1):
			var q = float(i) / n
			var wob = (hsh(k.seed, i) - 0.5) * 10.0
			mids.append(o + k.dir * (k.len * q) + side * (sin(q * 7.0 + k.seed) * 5.0 + wob * 0.5))
			halves.append((8.0 + STROKE_WIDTH * 0.36 * pow(q, 0.6) + wob * 0.8) * (0.6 + 0.4 * al))
		for layer in [[1.0, 7.0, rgba(122, 96, 255, 0.85 * al)], [1.0, 0.0, rgba(13, 9, 42, 0.96 * al)]]:
			ctx.fillStyle = layer[2]
			for i in range(n):
				var a = mids[i]; var b = mids[i + 1]
				var ha = halves[i] * layer[0] + layer[1]; var hb = halves[i + 1] * layer[0] + layer[1]
				ctx.beginPath()
				ctx.moveTo(a.x + side.x * ha, a.y + side.y * ha); ctx.lineTo(b.x + side.x * hb, b.y + side.y * hb)
				ctx.lineTo(b.x - side.x * hb, b.y - side.y * hb); ctx.lineTo(a.x - side.x * ha, a.y - side.y * ha)
				ctx.closePath(); ctx.fill()
			var tip = mids[n]; ctx.dot(tip.x, tip.y, halves[n] + layer[1] + 3)
		ctx.strokeStyle = rgba(120, 100, 230, 0.55 * al); ctx.lineWidth = 2
		for lane in [-0.55, -0.1, 0.4]:
			ctx.beginPath()
			for i in range(1, n + 1):
				var p = mids[i] + side * halves[i] * lane
				if i == 1: ctx.moveTo(p.x, p.y)
				else: ctx.lineTo(p.x, p.y)
			ctx.stroke()
		for i in range(14):  # splatter and drips
			var q = hsh(k.seed + 3, i)
			var at = o + k.dir * (k.len * q) + side * (hsh(i, k.seed) - 0.5) * STROKE_WIDTH * 1.7
			ctx.fillStyle = rgba(34, 22, 96, 0.9 * al); ctx.dot(at.x, at.y + (1 - al) * 22, 2.0 + hsh(k.seed, i + 40) * 4.5)
		ctx.save(); ctx.globalCompositeOperation = "lighter"
		glowAt(mids[n].x, mids[n].y, 62, rgba(120, 90, 255, 0.5 * al))
		ctx.restore()

# slowed foes drip with ink; the charging blade gathers droplets
func drawInkMarks() -> void:
	var all = enemies + [boss] if not bossDead else enemies
	for e in all:
		if e.slow > 0:
			for i in range(5):
				var ph = fposmod(stateT * 1.3 + i * 0.2, 1.0)
				ctx.fillStyle = rgba(96, 70, 220, (1 - ph) * clampf(e.slow, 0, 1))
				ctx.dot(e.x - cam.x + e.w * (0.12 + 0.19 * i), e.y + e.h * 0.35 + ph * e.h * 0.65, 2.6 + (1 - ph) * 2.0)
	var A = P.act
	if state == "play" and CH().element == "ink" and A != null and A.type == "atk" and A.heavy and A.t < A.wind:
		var s = shoulder()
		var tip = Vector2(s.x - cam.x, s.y) + Vector2(cos(P.swAng), sin(P.swAng)) * 74.0
		var g = A.t / A.wind
		for i in range(7):
			var an = i * TAU / 7 + stateT * 11
			ctx.fillStyle = rgba(110, 84, 240, 0.9); ctx.dot(tip.x + cos(an) * 26 * (1 - g * 0.7), tip.y + sin(an) * 26 * (1 - g * 0.7), 3.6)
		ctx.fillStyle = rgba(13, 9, 42, 0.95); ctx.dot(tip.x, tip.y, 4 + 9 * g)

func inkStroke(cx, cy, w, h, seed, col) -> void:
	ctx.fillStyle = col
	for k in range(3):
		rough(cx - w / 2 + k * 6, cy - h / 2 + (k - 1) * h * 0.22, w - k * 12, h * (0.7 - k * 0.12), seed + k * 5, h * 0.18); ctx.fill()
	for i in range(10):
		var a = hsh(seed, i) * TAU; var d = w * 0.35 + hsh(i, seed) * w * 0.2
		circ(cx + cos(a) * d, cy + sin(a) * d * 0.25, 1.5 + hsh(seed + i, 2) * 4)
func drawBanner(text, col, alpha, size := 64) -> void:
	ctx.save(); ctx.globalAlpha = alpha
	inkStroke(VW / 2.0, VH / 2.0, minf(VW - 80, text.length() * size * 0.62 + 200), size * 1.9, text.length(), rgba(8, 6, 12, 0.88))
	txt(text, VW / 2.0, VH / 2.0, size, col, "center", 6, Color(col))
	ctx.restore()

func drawTitleLogo() -> void:
	# school crest in the top-left corner of the title screen, fading in with a warm candle glow
	var a = clampf(stateT * 1.5, 0, 1)
	var cx = 100.0; var cy = 96.0
	var w = 140.0; var h = w * LOGO_H / LOGO_W
	var sc = screen_scale()
	var x0 = roundf((cx - w / 2) * sc) / sc; var y0 = roundf((cy - h / 2) * sc) / sc  # land on whole screen pixels
	ctx.save(); ctx.globalAlpha = a
	ctx.save(); ctx.globalCompositeOperation = "lighter"
	glowAt(cx, cy, 110, rgba(230, 170, 90, 0.16 + sin(stateT * 2.0) * 0.03))
	ctx.restore()
	var lt = logoTex(w)
	if lt.is_valid(): ctx.image(lt, Rect2(x0, y0, w, h))
	ctx.restore()

func drawBoard(x, y, w, n, hl) -> void:
	var rowH = 32
	var h = 72 + maxi(1, mini(n, board.size())) * rowH + (rowH + 8 if hl >= n else 0)
	parchment(x, y, w, h, 41)
	inkTxt("BESTENLISTE", x + w / 2, y + 30, 22, RED_INK, "center", 5)
	ctx.strokeStyle = rgba(42, 29, 18, 0.45); ctx.lineWidth = 1; ctx.beginPath(); ctx.moveTo(x + 40, y + 48); ctx.lineTo(x + w - 40, y + 48); ctx.stroke()
	if board.is_empty():
		inkTxt("Noch keine Einträge – sei der Erste!", x + w / 2, y + 88, 18, "#5a4632"); return
	var row = func(e, i, ry):
		var me = i == hl; var col = RED_INK if i < 3 else INK
		if me:
			ctx.save(); ctx.globalAlpha = 0.35; rough(x + 14, ry - 11, w - 28, 22, 50 + i, 2); ctx.fillStyle = "#e0a93a"; ctx.fill(); ctx.restore()
		inkTxt("%d." % (i + 1), x + 44, ry, 18, col, "right")
		inkTxt(str(e.name), x + 56, ry, 18, col, "left")
		if e.get("char", "") != "": inkTxt("Tintling" if e.char == "tint" else "Ritter", x + w - 178, ry + 1, 13, "#7a6448", "right")
		inkTxt(fmt(e.time), x + w - 112, ry, 18, col, "right")
		inkTxt("† %d" % int(e.deaths), x + w - 24, ry, 16, "#5a4632", "right")
	for i in range(mini(n, board.size())): row.call(board[i], i, y + 72 + i * rowH)
	if hl >= n:
		var ry = y + 72 + n * rowH + 8
		inkTxt("···", x + w / 2, ry - 14, 16, "#5a4632"); row.call(board[hl], hl, ry + 6)

func drawCharCard(i) -> void:
	var c = CHARS[i]; var r = charCard(i); var sel = i == charIdx
	ctx.save()
	if not sel: ctx.globalAlpha = 0.6
	if sel:
		glowAt(r.x + r.w / 2, r.y + r.h / 2, r.w * 0.8, rgba(230, 196, 122, 0.25))
	parchment(r.x, r.y, r.w, r.h, 60 + i * 7)
	inkTxt(c.name, r.x + r.w / 2, r.y + 38, 28, RED_INK, "center", 2)
	inkTxt("Waffe: " + c.weapon, r.x + r.w / 2, r.y + 70, 17, "#5a4632", "center", 1)
	var px = r.x + 40; var py = r.y + 90; var pw = r.w - 80; var ph = 190.0
	ctx.fillStyle = "#0c0a0e"; ctx.fillRect(px, py, pw, ph)
	glowAt(px + pw / 2, py + ph / 2, pw * 0.6, rgba(60, 46, 70, 0.9))
	ctx.strokeStyle = "#8a6a2a"; ctx.lineWidth = 3; ctx.strokeRect(px, py, pw, ph)
	glowAt(px + pw / 2, py + ph / 2 - 10, 110, rgba(255, 200, 90, 0.22) if c.id == "tint" else rgba(255, 160, 70, 0.3))
	ctx.fillStyle = "#1a1612"; ctx.fillRect(px, py + ph - 22, pw, 22)
	ctx.save(); ctx.beginPath(); ctx.rect(px, py, pw, ph); ctx.clip()
	previewChar(c.id, px + pw / 2 - 20, py + ph - 22, 2.0, sel)
	ctx.restore()
	for k in range(c.desc.size()): inkTxt(c.desc[k], r.x + r.w / 2, r.y + 296 + k * 20, 16, INK)
	inkTxt("Q · " + c.ability, r.x + r.w / 2, r.y + 338, 16, RED_INK, "center", 1)
	inkTxt(c.abDesc, r.x + r.w / 2, r.y + 356, 13, "#5a4632")
	for k in range(c.stats.size()):
		var yy = r.y + 380 + k * 19
		inkTxt(c.stats[k][0], r.x + 80, yy, 15, "#5a4632", "left")
		for d in range(3):
			ctx.fillStyle = RED_INK if d < c.stats[k][1] else rgba(42, 29, 18, 0.18); circ(r.x + 220 + d * 22, yy, 7)
	ctx.restore()
func previewChar(id, x, feetY, sc, active) -> void:
	var fake = {"x": -12.0, "y": -38.0, "w": 24.0, "h": 38.0, "vx": 0.0, "vy": 0.0, "face": 1.0, "ground": true, "act": null, "inv": 0.0, "ghosts": [], "trail": 0, "run": 0.0,
		"hp": 100.0, "maxHp": 100.0, "swAng": (-0.7 + sin(stateT * 2) * 0.15) if active else -0.7, "swPrev": 0.9}
	var n = EYES.size()
	ctx.save(); ctx.translate(x, feetY); ctx.scale(sc, sc)
	if id == "tint": drawTintling(fake, 0.0, stateT)
	else: drawKnight(fake, 0.0, stateT)
	ctx.restore()
	EYES.resize(n)

# ===================================================================== frame
func render_frame() -> void:
	EYES.clear()
	cvW.begin(); cvU.begin()
	ctx = cvW
	var sh = Vector2(rnd(-shake, shake) * 0.6, rnd(-shake, shake) * 0.6) if shake > 0 else Vector2.ZERO
	RenderingServer.canvas_item_set_transform(world_root, Transform2D(0.0, sh))
	var TH = THEMES[LEVELS[level].theme]
	drawSky()
	drawLayer("far", 0.12)
	if old_bg:
		drawLayer("mid", 0.3)
		drawRays()
		drawLayer("lib" if TH.lib else "near", 0.55)
		if TH.tint != null:
			ctx.fillStyle = TH.tint; ctx.fillRect(0, 0, VW, VH)
	else:
		drawWall()
	drawBanners()
	for t in torches: drawTorch(t)
	for s in shrines: drawShrine(s)
	drawDoor()
	var sx = maxi(0, floori(cam.x)); var sw = mini(VW + 2, int(COLS * T) - sx)
	var k_lvl = Vector2(lvl_vp.size) / Vector2(lvl_vp.size_2d_override)
	ctx.image(lvl_vp.get_texture().get_rid(), Rect2(sx - cam.x, 0, sw, VH), Rect2(sx * k_lvl.x, 0, sw * k_lvl.x, VH * k_lvl.y))
	for k in CANDLES: drawCandle(k)
	for b in pickups: drawPickup(b)
	ctx.tint = slowTint(boss); drawBoss(boss)
	for e in enemies:
		if e.get("duel", false): continue  # the other duellist is drawn as a player below
		ctx.tint = slowTint(e); drawEnemy(e)
	ctx.tint = Color.WHITE
	drawPlayer()
	if state.begins_with("duel_") or state == "duel": duel.draw_opponent()
	drawShots()
	drawInk()
	var it = ctx._item()
	for p in parts:
		if not p.add:
			var pc = ctx._pc(p.c)
			RenderingServer.canvas_item_add_rect(it, Rect2(p.x - cam.x - p.r / 2, p.y - p.r / 2, p.r, p.r), Color(pc.r, pc.g, pc.b, clampf(p.l / p.m, 0, 1)))
	drawGate()
	drawBarriers()

	lights_n = 0; lights_arr.clear(); lights_col.clear()
	addlight(P.x + P.w / 2 - cam.x, P.y + 10, 400.0, 0.95, null)
	if state.begins_with("duel"): duel.add_lights()
	for t in torches:
		var fl = sin(stateT * 13 + t.ph) * 12 + sin(stateT * 5 + t.ph) * 8
		addlight(t.x - cam.x, t.y - 8, 300 + fl, 1.0, rgba(255, 140, 50, 0.34))
	for k in CANDLES: addlight(k.x - cam.x, k.y - 4, 70 + sin(stateT * 9 + k.ph) * 5, 0.7, rgba(255, 160, 60, 0.3))
	for s in shrines: addlight(s.x + 24 - cam.x, s.y - 76, 300.0 if s.lit else 90.0, 1.0 if s.lit else 0.4, rgba(255, 150, 60, 0.4) if s.lit else null)
	if bossDead and not exitDoor.is_empty(): addlight(exitDoor.x + exitDoor.w / 2 - cam.x, exitDoor.y + 80, 360.0, 1.0, rgba(255, 230, 170, 0.4))
	for e in EYES: addlight(e.x, e.y, e.r * 2.2, 0.5, null)
	if not old_bg:
		for wx in wall_windows: addlight(wx - cam.x, 300.0, 230.0, 0.75, null)  # moonlit windows
	for f in blasts:
		if f.delay <= 0: addlight(f.p.x - cam.x, f.p.y, 230.0, clampf(f.t / 0.4, 0, 1), rgba(255, 130, 40, 0.4))
	for k in strokes:
		for q in [0.2, 0.6, 1.0]:
			var sp = k.o + k.dir * (k.len * q)
			addlight(sp.x - cam.x, sp.y, 170.0, clampf(k.t / 0.45, 0, 1), rgba(110, 90, 255, 0.28))
	if not "nolight" in dbg: lighting()

	ctx.save(); ctx.globalCompositeOperation = "lighter"
	for e in EYES:
		glowAt(e.x, e.y, e.r, e.c)
		if e.dot != null:
			ctx.fillStyle = e.dot; circ(e.x, e.y, 2)
	it = ctx._item()
	for p in parts:
		if p.add:
			var pc2 = ctx._pc(p.c)
			RenderingServer.canvas_item_add_circle(it, Vector2(p.x - cam.x, p.y), p.r, Color(pc2.r, pc2.g, pc2.b, clampf(p.l / p.m, 0, 1)))
	var ac = rgba(180, 170, 160, 0.25)
	for a in ash:
		RenderingServer.canvas_item_add_rect(it, Rect2(a.x, a.y, a.r, a.r), ac)
	ctx.restore()
	drawBlasts()
	drawWaves()
	drawStrokes(); drawInkMarks()  # ink is dark: drawn normally, not additively
	for i in range(8):
		var fx = fposmod(i * 290 - cam.x * 1.1 + stateT * (14 + i * 3), VW + 500) - 250
		ctx.glowE(fx, 640 + sin(stateT * 0.5 + i) * 8, 260, 46, rgba(150, 165, 195, 0.12))
	for i in range(12):
		var wx = 500 + i * 1150; var x3 = wx - cam.x * 1.35
		if not old_bg or x3 < -140 or x3 > VW + 40 or cam.x > (GATE_COL - 8) * T: continue
		ctx.fillStyle = rgba(2, 2, 4, 0.6); ctx.fillRect(x3, 0, 60, VH); ctx.fillRect(x3 - 10, VH - 50, 80, 50); ctx.fillRect(x3 - 8, 0, 76, 26)

	ctx = cvU
	if not "novig" in dbg: ctx.image(vig_tex.get_rid(), Rect2(0, 0, VW, VH))
	ctx.save(); ctx.globalCompositeOperation = "lighter"; ctx.fillStyle = rgba(255, 200, 140, 0.035); ctx.fillRect(0, 0, VW, VH); ctx.restore()
	if flashT > 0:
		ctx.fillStyle = rgba(255, 242, 220, flashT * 0.45); ctx.fillRect(0, 0, VW, VH)
	if not "nograin" in dbg: ctx.tiled(grain_tex.get_rid(), Rect2(-256 + rnd(0, 256), -256 + rnd(0, 256), VW + 512, VH + 512), Color(1, 1, 1, 0.04))

	if state.begins_with("duel"):
		duel.draw_ui()
	elif state == "play":
		drawSigns()
		playerMsg(); hud()
		if bannerT > 0: drawBanner(bannerText, bannerCol, clampf(minf(bannerT, 3.2 - bannerT) * 2, 0, 1))
		if boss.st == "intro": drawBanner(BOSSDEF[boss.kind].title, "#e8dcc0", clampf(minf(boss.stT, 2.2 - boss.stT) * 2, 0, 1), 72)
		if resetArm > 0: prompt(VW / 2.0, 110, "Neustart?  Nochmal R drücken")
	elif state == "levelclear":
		hud()
		ctx.fillStyle = rgba(0, 0, 0, minf(0.55, stateT * 0.4)); ctx.fillRect(0, 0, VW, VH)
		drawBanner("%s ABGESCHLOSSEN" % chapterName(level), "#e6c47a", clampf(minf(stateT * 1.5, (2.8 - stateT) * 2), 0, 1), 56)
	elif state == "dead":
		if resetArm > 0: prompt(VW / 2.0, 110, "Neustart?  Nochmal R drücken")
		ctx.fillStyle = rgba(0, 0, 0, minf(0.6, stateT * 0.4)); ctx.fillRect(0, 0, VW, VH)
		drawBanner("ERLOSCHEN", "#a3201c", clampf(stateT * 0.8, 0, 1) * clampf((3.6 - stateT) * 2, 0, 1), 96)
	elif state == "title":
		ctx.fillStyle = rgba(0, 0, 0, 0.5); ctx.fillRect(0, 0, VW, VH)
		drawTitleLogo()
		txt("TINTLING", VW / 2.0, 150, 110, "#efe3c4", "center", 18, Color("#e6c47a"))
		txt("— Asche der stillen Hallen —", VW / 2.0, 232, 28, "#b8a47a", "center", 3)
		var rows = [["A / D  ·  ← →", "laufen"], ["LEERTASTE", "springen"], ["Maus", "Sense zielt auf den Zeiger"], ["Klick  ·  J", "leichter Schlag"], ["Rechtsklick  ·  K", "Spezialschlag (blauer Stern)"],
			["SHIFT", "Dash (unverwundbar)"], ["E", "Heiltrank"], ["Q", "Fähigkeit (Glut / Tinte)"], ["W  ·  ↑", "an der Laterne rasten"], ["nach unten schlagen", "in der Luft: hochfedern"], ["R, R", "Neustart (2× drücken)"]]
		for i in range(rows.size()):
			txt(rows[i][0], VW / 2.0 - 256, 300 + i * 30, 18, "#e6c47a", "right"); txt(rows[i][1], VW / 2.0 - 230, 300 + i * 30, 18, "#d8ccb0", "left")
		drawBoard(VW / 2.0 + 140, 280, 430, 10, -1)
		var labels = ["LEVEL-MODUS", "DUELL-ARENA"]; var subs = ["Abenteuer allein", "online gegen einen Mitspieler"]
		for i in range(2):
			var r = titleBtn(i); var on = titleSel == i
			ctx.fillStyle = "#e6c47a" if on else "#4a3d2a"; ctx.fillRect(r.x - 3, r.y - 3, r.w + 6, r.h + 6)
			ctx.fillStyle = rgba(18, 14, 24, 0.94) if on else rgba(10, 8, 14, 0.9); ctx.fillRect(r.x, r.y, r.w, r.h)
			txt(labels[i], r.x + r.w / 2, r.y + 28, 26, "#efe3c4" if on else "#8a7a5a", "center", 3)
			txt(subs[i], r.x + r.w / 2, r.y + 48, 14, "#b8a47a" if on else "#6f6658")
		txt("← →  wählen      ENTER  los", VW / 2.0, 702, 15, "#8a8070", "center", 2)
	elif state == "char":
		ctx.fillStyle = rgba(0, 0, 0, 0.6); ctx.fillRect(0, 0, VW, VH)
		txt("Wähle deinen Wanderer", VW / 2.0, 92, 44, "#efe3c4", "center", 3)
		for i in range(CHARS.size()): drawCharCard(i)
		txt("← →  wählen      ENTER  " + ("zum Duell" if duel_mode else "starten") + "      ESC  zurück", VW / 2.0, 640, 21, "#b8a47a", "center", 2)
		txt("Klick auf eine Karte wählt sie – nochmal klicken startet", VW / 2.0, 676, 16, "#8a8070")
	elif state == "name":
		ctx.fillStyle = rgba(0, 0, 0, 0.6); ctx.fillRect(0, 0, VW, VH)
		txt("Wie heißt du, Wanderer?", VW / 2.0, 230, 44, "#efe3c4", "center", 3)
		var w = 480.0; var x4 = (VW - w) / 2; var y4 = 290.0
		parchment(x4, y4, w, 96, 21)
		ctx.strokeStyle = rgba(42, 29, 18, 0.5); ctx.lineWidth = 1.5; ctx.beginPath(); ctx.moveTo(x4 + 50, y4 + 66); ctx.lineTo(x4 + w - 50, y4 + 66); ctx.stroke()
		var caret = "|" if (Time.get_ticks_msec() / 500) % 2 == 1 else " "
		if nameInput != "": inkTxt(nameInput + caret, VW / 2.0, y4 + 44, 38, INK, "center", 2)
		else: inkTxt("Name eingeben" + caret, VW / 2.0, y4 + 44, 28, rgba(42, 29, 18, 0.45), "center", 1)
		txt("ENTER  starten        ESC  zurück", VW / 2.0, 470, 22, "#b8a47a", "center", 2)
		txt("max. 12 Zeichen", VW / 2.0, 510, 16, "#6f6658")
	elif state == "win":
		ctx.fillStyle = rgba(0, 0, 0, minf(0.75, stateT * 0.5)); ctx.fillRect(0, 0, VW, VH)
		txt("DU HAST DIE HALLEN VERLASSEN", VW / 2.0, 110, 50, "#e6c47a", "center", 4, Color("#e6c47a"))
		txt("%s   ·   Zeit %s   ·   Tode %d" % [playerName, fmt(time), deaths], VW / 2.0, 180, 26, "#e8dcc0", "center", 2)
		if lastRank >= 0: txt("Platz %d von %d" % [lastRank + 1, board.size()], VW / 2.0, 222, 24, "#e6c47a" if lastRank < 3 else "#b8a47a", "center", 2)
		drawBoard(VW / 2.0 - 230, 260, 460, 10, lastRank)
		if stateT > 1.5 and (Time.get_ticks_msec() / 700) % 2 == 1: txt("Drücke eine Taste", VW / 2.0, 668, 26, "#efe3c4", "center", 4)

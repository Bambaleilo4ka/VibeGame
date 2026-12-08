class_name TSprites
extends TRender
## Detailed versions of the characters, foes, bosses and props. Same shapes, sizes and palette as the
## originals in render.gd, which stay untouched: F2 switches between both (`classic`).

const OUT := "#0b0910"

# ===================================================================== helpers
func shp(pts: Array, fill_col = null, line = null, lw := 1.4) -> void:
	ctx.beginPath()
	for i in range(0, pts.size(), 2):
		if i == 0: ctx.moveTo(pts[0], pts[1])
		else: ctx.lineTo(pts[i], pts[i + 1])
	ctx.closePath()
	paint(fill_col, line, lw)
func paint(fill_col = null, line = null, lw := 1.4) -> void:
	if fill_col != null:
		ctx.fillStyle = fill_col; ctx.fill()
	if line != null:
		ctx.strokeStyle = line; ctx.lineWidth = lw; ctx.stroke()
func ln(pts: Array, col, lw := 1.0) -> void:
	ctx.beginPath(); ctx.moveTo(pts[0], pts[1])
	for i in range(2, pts.size(), 2): ctx.lineTo(pts[i], pts[i + 1])
	ctx.strokeStyle = col; ctx.lineWidth = lw; ctx.stroke()
func box(x, y, w, h, r, fill_col, line = null, lw := 1.2) -> void:
	ctx.beginPath(); ctx.roundRect(x, y, w, h, r); paint(fill_col, line, lw)
func oval(x, y, rx, ry, fill_col, line = null, lw := 1.2) -> void:
	ctx.beginPath(); ctx.ellipse(x, y, rx, ry, 0, 0, 7); paint(fill_col, line, lw)
func grad(x0, y0, x1, y1, a, b, c = null):
	var g = ctx.createLinearGradient(x0, y0, x1, y1)
	g.addColorStop(0, a)
	if c == null: g.addColorStop(1, b)
	else:
		g.addColorStop(0.45, b); g.addColorStop(1, c)
	return g
func flameShape(x, base, w, h, lean, col) -> void:
	ctx.beginPath(); ctx.moveTo(x - w, base)
	ctx.quadraticCurveTo(x - w * 1.25, base - h * 0.55, x + lean, base - h)
	ctx.quadraticCurveTo(x + w * 1.25, base - h * 0.55, x + w, base)
	ctx.arc(x, base, w, 0, PI); ctx.fillStyle = col; ctx.fill()

# ===================================================================== heroes
func swingTrail(pp, sx, sy, radius, A, base_col: Color, width, heavy_col: Color) -> void:
	if pp.trail == 0 or A == null or A.type != "atk": return
	var col = heavy_col if A.heavy else base_col
	ctx.save(); ctx.globalCompositeOperation = "lighter"
	for i in range(6):
		var from = A.s0 + (pp.swAng - A.s0) * (i / 6.0)
		ctx.strokeStyle = Color(col.r, col.g, col.b, 0.05 + i * 0.055); ctx.lineWidth = width - i * 3
		ctx.beginPath(); ctx.arc(sx, sy, radius, minf(from, pp.swAng), maxf(from, pp.swAng)); ctx.stroke()
	ctx.strokeStyle = Color(1, 1, 1, 0.7); ctx.lineWidth = 2
	ctx.beginPath(); ctx.arc(sx, sy, radius + width * 0.3, minf(A.s0 + (pp.swAng - A.s0) * 0.5, pp.swAng), maxf(A.s0 + (pp.swAng - A.s0) * 0.5, pp.swAng)); ctx.stroke()
	ctx.restore()

func drawKnight(pp, camx, t) -> void:
	if classic: super(pp, camx, t); return
	if pp.inv > 0.05 and (pp.act == null or pp.act.type != "dash") and floori(pp.inv * 16) % 2 == 1: return
	var f = pp.face; var cx = pp.x + pp.w / 2 - camx; var fy = pp.y + pp.h; var A = pp.act; var hpk = clampf(pp.hp / pp.maxHp, 0, 1)
	ctx.save()
	for g in pp.ghosts:
		var gx = g.x + pp.w / 2 - camx; var al = g.l / 0.22
		ctx.globalAlpha = al * 0.4; ctx.fillStyle = "#ffb070"
		ctx.fillRect(gx - 9, g.y + 8, 18, 26); ell(gx, g.y + 4, 19, 4)
	ctx.globalAlpha = 1.0
	if A != null and A.type == "dash": dash_smear(pp, cx, f, rgba(255, 160, 80, 0), rgba(255, 190, 120, 0.45))
	var y = pp.y + (8 if (A != null and A.type == "rest") else 0)
	var vx = pp.vx; var moving = absf(vx) > 10 and pp.ground
	var sway = sin(t * 6) * 3; var flow = clampf(-vx / 300, -1, 1) * 14 * f
	var bob = absf(sin(pp.run / 9)) * 1.2 if moving else sin(t * 2.4) * 0.5
	y -= bob
	# cloak: outer cloth, crimson lining, folds
	var tail = cx - f * (21 + absf(flow) + sway)
	ctx.beginPath(); ctx.moveTo(cx - f * 4, y + 12)
	ctx.quadraticCurveTo(cx - f * (16 - flow), y + 20, tail, fy - 1)
	for i in range(5): ctx.lineTo(tail + f * (i + 0.5) * 6.2, fy - 1 - (5 if i % 2 == 0 else 0) - sin(t * 8 + i) * 0.8)
	ctx.lineTo(cx + f * 8, y + 14); ctx.closePath()
	paint(grad(0, y + 12, 0, fy, "#2e1c24", "#120b10"), "#8a2830", 1.5)
	shp([cx - f * 4, y + 15, cx - f * (14 + absf(flow) * 0.7), fy - 7, cx - f * 6, fy - 9], rgba(138, 34, 44, 0.75))
	# iron greaves and boots
	var step = sin(pp.run / 9) * 6 if moving else 0.0
	var air = 3 if not pp.ground else 0
	for s in [-1, 1]:
		var foot = cx + s * 4 + (-s) * step
		ln([cx + s * 4, fy - 10, foot, fy - air - 2], "#2a2a34", 5)
		ln([cx + s * 4 - 1, fy - 10, foot - 1, fy - air - 3], "#6c6c80", 1.2)
		box(foot - 3.5 + f * 1.5, fy - air - 4, 8, 4.5, 1.5, "#3c3c4a", OUT, 1)
	# wax body with drips and a melted hem
	box(cx - 9.5, y + 5, 19, fy - 9 - (y + 5), 4, grad(cx - 10, 0, cx + 10, 0, "#a8916a", "#fbf3dc", "#86744e"), OUT, 1.4)
	for d in [[-8, 10], [-3, 17], [3, 8], [6, 13]]:
		box(cx + d[0], y + 5, 3, d[1], 1.5, "#f9f2de")
		oval(cx + d[0] + 1.5, y + 5 + d[1], 2.1, 2.6, "#f9f2de")
		ctx.fillStyle = "#ffffff"; ctx.fillRect(cx + d[0] + 0.5, y + 4 + d[1], 1, 1.8)
	# tabard with gold sigil
	shp([cx - 6, y + 17, cx + 6, y + 17, cx + 5, fy - 9, cx, fy - 6, cx - 5, fy - 9], grad(0, y + 17, 0, fy - 6, "#9c2c34", "#5a141c"), OUT, 1)
	ln([cx - 5, y + 18.5, cx + 5, y + 18.5], "#c9a24a", 1)
	shp([cx, y + 20, cx + 2.8, y + 23.5, cx, y + 28, cx - 2.8, y + 23.5], "#e8c15c")
	circ(cx, y + 23.5, 1.1)
	box(cx - 10, fy - 17, 20, 3.5, 1, "#2a1a14", OUT, 0.8)
	box(cx - 2.5, fy - 17.6, 5, 4.6, 1, "#e0b650", "#6a4a14", 0.8)
	# gorget and pauldrons
	oval(cx, y + 15.5, 12, 4.2, "#565666", OUT)
	ln([cx - 9, y + 14, cx + 9, y + 14], "#a9a9bd", 1.2)
	for s in [-1, 1]:
		oval(cx + s * 10.5, y + 17, 4.8, 4, grad(0, y + 13, 0, y + 21, "#8c8ca2", "#3a3a48"), OUT)
		ctx.fillStyle = "#d9d9e8"; circ(cx + s * 11, y + 16, 0.9)
	# face in the wax
	for ex in [-3.4, 3.2]:
		oval(cx + f * 2 + ex, y + 9, 2.6, 2.2, "#2a1a10")
		ctx.fillStyle = "#ffd97a"; circ(cx + f * 2.6 + ex, y + 9, 1.3)
	eye(cx + f * 2, y + 9, 10, rgba(255, 170, 60, 0.55))
	# wide iron hat
	ctx.beginPath(); ctx.moveTo(cx - 10.5, y + 3); ctx.quadraticCurveTo(cx - 10, y - 8, cx - 3.5, y - 10); ctx.lineTo(cx + 3.5, y - 10); ctx.quadraticCurveTo(cx + 10, y - 8, cx + 10.5, y + 3); ctx.closePath()
	paint(grad(cx - 10, 0, cx + 10, 0, "#2c2c38", "#6a6a7e", "#22222c"), OUT)
	box(cx - 10.5, y - 1.6, 21, 3.2, 0.5, "#8a2830")
	box(cx + f * 4 - 2, y - 2.4, 4, 4.8, 0.8, "#e0b650", "#6a4a14", 0.8)
	oval(cx + f, y + 4, 21, 4.8, grad(0, y, 0, y + 9, "#4a4a5c", "#191920"), OUT)
	ctx.strokeStyle = "#b4b4ca"; ctx.lineWidth = 1; ctx.beginPath(); ctx.ellipse(cx + f, y + 3.6, 20, 4, 0, PI, 0); ctx.stroke()
	# the candle on the hat is the health display: it burns down, its wax runs over the crown, the flame gutters
	var melted = 1.0 - hpk
	var cndl = lerpf(1.5, 10.0, hpk)
	var ctop = y - 10 - cndl
	box(cx - 3.2, ctop, 6.4, cndl + 1.5, 1.5, grad(cx - 3, 0, cx + 3, 0, "#bba67a", "#fbf3dc", "#9c8a60"), OUT, 1)
	box(cx - 4.8, y - 11, 9.6, 2.8, 1, "#c9a24a", "#4a3410", 0.8)
	if hpk < 0.8: box(cx - 5.5, y - 9.5, 2.4, 2.0 + melted * 7, 1.2, "#f4ecd6")
	if hpk < 0.55: box(cx + 3.2, y - 9.5, 2.4, 1.5 + melted * 6, 1.2, "#f4ecd6")
	if hpk < 0.35:
		oval(cx, y - 9.2, 6.5, 2.2, "#f4ecd6")
		box(cx - 1, y - 9, 2.2, 7, 1.1, "#f4ecd6")
	ln([cx, ctop, cx + 0.6, ctop - 3.5], "#1a1210", 1.6)
	var charging = A != null and A.type == "charge"  # Q: the scythe heated in the head flame
	var heat = clampf(A.t / A.dur, 0, 1) if charging else clampf(pp.get("buffT", 0.0), 0, 1)
	var k = 0.22 + 0.78 * hpk
	if hpk < 0.3: k *= 0.7 + 0.45 * absf(sin(t * 17) * sin(t * 7.3))  # guttering
	var fh = (13 + sin(t * 14) * 1.8 + sin(t * 9.3) * 1.1) * k
	fh *= 1.0 + (1.8 * heat if charging else 0.35 * heat)
	var lean = clampf(-vx / 320, -1, 1) * 6 + sin(t * 5)
	var by = ctop - 3
	flameShape(cx, by, 6.2 * k, fh * 1.15, lean * 1.15, rgba(255, 90, 30, 0.45))
	flameShape(cx, by, 5 * k, fh, lean, "#ff4a2a" if hpk < 0.3 else "#ff8a2a")
	flameShape(cx, by, 3.4 * k, fh * 0.7, lean * 0.7, "#ff9a5a" if hpk < 0.3 else "#ffd166")
	flameShape(cx, by, 1.8 * k, fh * 0.42, lean * 0.4, "#fff6d8")
	if hpk < 0.4:  # smoke from a dying wick
		for i in range(4):
			var ph = fposmod(t * 0.7 + i * 0.25, 1.0)
			ctx.fillStyle = rgba(180, 175, 170, (1 - ph) * 0.5 * (1 - hpk / 0.4)); circ(cx + sin(ph * 7 + i) * 4, by - fh - 2 - ph * 24, 2 + ph * 4)
	for i in range(3):
		var ph = fposmod(t * 1.3 + i * 0.33, 1.0)
		ctx.fillStyle = rgba(255, 180, 80, (1 - ph) * 0.8); circ(cx + lean * ph + sin(ph * 9 + i) * 3, by - fh - ph * 12, 1.1 * (1 - ph) + 0.4)
	eye(cx + lean * 0.5, by - fh * 0.45, 12 + 34 * hpk, rgba(255, 170, 70, 0.75))
	if A != null and A.type == "heal":
		var hx = cx + f * 12; var hy = y + 6 - minf(1.0, A.t * 4) * 6
		oval(hx, hy, 5.5, 5.5, grad(0, hy - 5, 0, hy + 5, "#ffb347", "#c4561a"), OUT)
		box(hx - 2, hy - 10, 4, 5, 1, "#a07850", OUT, 0.8)
		ctx.fillStyle = "#ffffff"; circ(hx - 2, hy - 2, 1.2)
		eye(hx, hy, 40, rgba(255, 150, 60, 0.6))
	# the scythe
	var sx = cx + f * 4; var sy = y + 18; var ang = pp.swAng
	var L = 76.0 if (A != null and A.get("heavy", false)) else 66.0
	swingTrail(pp, sx, sy, L + 14, A, Color(1.0, 0.84, 0.66).lerp(Color(1.0, 0.43, 0.12), heat), 24, Color(1.0, 0.45, 0.1))
	ctx.save(); ctx.translate(sx, sy); ctx.rotate(ang)
	ln([-15, 0, L, 0], OUT, 6.5)
	ln([-14, 0, L, 0], "#5a3820", 4.4)
	ln([-12, -1.2, L - 3, -1.2], "#9a6c40", 1.1)
	for gx in [1, 6, 11, 16]: ln([gx, -2.6, gx + 3, 2.6], "#20120a", 1.8)
	oval(-15, 0, 3, 3, "#c9a24a", OUT)
	box(26, -3.2, 3.5, 6.4, 1, "#8c8c9c", OUT, 0.8)
	var side = (signf(A.s1 - A.s0) if signf(A.s1 - A.s0) != 0 else 1.0) if (A != null and A.type == "atk") else 1.0
	ctx.save(); ctx.translate(L, 0); ctx.scale(1, side)
	ctx.beginPath(); ctx.moveTo(4, -4); ctx.quadraticCurveTo(15, 25, -31, 49); ctx.quadraticCurveTo(-8, 27, -5, 3); ctx.closePath()
	paint(grad(0, 0, -30, 46, Color("#ffffff").lerp(Color("#fff3b8"), heat), Color("#a9b4c6").lerp(Color("#ff8a20"), heat), Color("#4a5264").lerp(Color("#d8320c"), heat)), OUT, 1.4)
	ctx.beginPath(); ctx.moveTo(1, 2); ctx.quadraticCurveTo(7, 22, -20, 40); paint(null, rgba(60, 72, 96, 0.9), 1.6)
	ctx.restore()
	box(L - 7, -5, 11, 10, 2, grad(0, -5, 0, 5, "#e8c870", "#7a5a20"), OUT)
	ctx.restore()
	if heat > 0:  # the red-hot blade glows
		eye(sx + cos(ang) * (L - 4) + sin(ang) * 18 * side, sy + sin(ang) * (L - 4) - cos(ang) * 18 * side, 30 + 14 * heat + sin(t * 9) * 3, rgba(255, 90, 20, 0.55 * heat))
	ctx.restore()

# an ink-filled glass shape: ink below `level`, pale empty glass above it
func inkGlass(x, cy, rx, ry, level, low, t) -> void:
	oval(x, cy, rx, ry, rgba(196, 214, 250, 0.55))
	if level < cy + ry:
		ctx.save(); ctx.beginPath(); ctx.ellipse(x, cy, rx, ry, 0, 0, 7); ctx.clip()
		ctx.beginPath(); ctx.moveTo(x - rx - 2, cy + ry + 2)
		for i in range(7): ctx.lineTo(x - rx - 2 + (2 * rx + 4) * i / 6.0, level + sin(i * 1.7 + t * 5) * 0.9)
		ctx.lineTo(x + rx + 2, cy + ry + 2); ctx.closePath()
		ctx.fillStyle = grad(0, maxf(level, cy - ry), 0, cy + ry, "#a0143c" if low else "#1b2fa8", "#34040f" if low else "#050830"); ctx.fill()
		ctx.restore()
		if level > cy - ry + 1:  # the surface of the ink
			var half = rx * sqrt(maxf(0.0, 1.0 - pow((level - cy) / ry, 2)))
			ln([x - half + 1, level, x + half - 1, level], rgba(235, 242, 255, 0.95), 1.4)

func drawTintling(pp, camx, t) -> void:
	if classic: super(pp, camx, t); return
	if pp.inv > 0.05 and (pp.act == null or pp.act.type != "dash") and floori(pp.inv * 16) % 2 == 1: return
	var f = pp.face; var cx = pp.x + pp.w / 2 - camx; var fy = pp.y + pp.h; var A = pp.act
	ctx.save()
	for g in pp.ghosts:
		var gx = g.x + pp.w / 2 - camx; var al = g.l / 0.22
		ctx.globalAlpha = al * 0.45; ctx.fillStyle = "#7fa8ff"
		ell(gx, g.y + 22, 13, 9); circ(gx + g.f * 2, g.y + 4, 11)
	ctx.globalAlpha = 1.0
	if A != null and A.type == "dash": dash_smear(pp, cx, f, rgba(140, 180, 255, 0), rgba(160, 200, 255, 0.45))
	var y = pp.y + (8 if (A != null and A.type == "rest") else 0)
	var vx = pp.vx; var mov = absf(vx) > 10 and pp.ground
	var sway = sin(t * 6) * 3; var flow = clampf(-vx / 300, -1, 1) * 14 * f
	y -= absf(sin(pp.run / 9)) * 1.4 if mov else sin(t * 2.6) * 0.8
	# legs with little ink feet
	var step = sin(pp.run / 9) * 6 if mov else 0.0
	var air = 3 if not pp.ground else 0
	for s in [-1, 1]:
		var foot = cx + s * 4 + (-s) * step
		ln([cx + s * 4, fy - 11, foot, fy - air - 1.5], "#c8d6ec", 3.2)
		oval(foot + f * 1.8, fy - air - 1.2, 4, 2.2, "#e8f0ff", OUT, 0.8)
	# the ink is the health: it drains from the head first, then from the body
	var hpk = clampf(pp.hp / pp.maxHp, 0, 1); var low = hpk < 0.3
	var head_level = lerpf(y + 13.5, y - 6.5, clampf((hpk - 0.3) / 0.7, 0, 1))  # the head holds most of it
	var body_level = lerpf(fy - 7.0, fy - 26.5, clampf(hpk / 0.3, 0, 1))  # the body is the last reserve
	inkGlass(cx, fy - 16, 11.5, 9.5, body_level, low, t)
	oval(cx, fy - 16, 11.5, 9.5, null, "#d4e2f8", 1.8)
	ctx.strokeStyle = rgba(190, 215, 255, 0.6); ctx.lineWidth = 1.6; ctx.beginPath(); ctx.arc(cx - f * 2, fy - 17, 6.5, 2.6, 4.2); ctx.stroke()
	var leaks = 2 + int((1.0 - hpk) * 4)  # the more hurt, the more it leaks
	for i in range(leaks):
		var ph = fposmod(t * 0.9 + i * 1.0 / leaks, 1.0)
		var dc = Color(0.55, 0.12, 0.28, 1 - ph) if low else rgba(40, 54, 110, 1 - ph)
		ctx.fillStyle = dc; circ(cx - 8 + fposmod(i * 7.0, 17.0), fy - 9 + ph * 9, 1.8 * (1 - ph) + 0.6)
	# scarf with two tails
	var s2 = sin(t * 7 + 1.4) * 3
	for tl in [[sway, "#c2552d", 0.0], [s2, "#93381c", 5.0]]:
		ctx.beginPath(); ctx.moveTo(cx - f * 6, y + 16)
		ctx.quadraticCurveTo(cx - f * (16 + absf(flow)), y + 14 + tl[0] + tl[2], cx - f * (27 + absf(flow) - tl[2]), y + 22 + tl[0] + tl[2])
		ctx.lineTo(cx - f * (21 + absf(flow) - tl[2]), y + 27 + tl[0] + tl[2])
		ctx.quadraticCurveTo(cx - f * 12, y + 21 + tl[2] * 0.5, cx, y + 19); ctx.closePath()
		paint(tl[1], OUT, 1)
	box(cx - 10.5, y + 13.5, 21, 6, 2.5, grad(0, y + 13, 0, y + 20, "#e2703f", "#a43f1f"), OUT)
	ln([cx - 8, y + 15.5, cx + 8, y + 15.5], rgba(255, 200, 150, 0.7), 1)
	# hood, face, quill feather
	ctx.beginPath(); ctx.moveTo(cx - 14.5, y + 14); ctx.quadraticCurveTo(cx - 16, y - 9, cx - f * 3, y - 11.5); ctx.quadraticCurveTo(cx + 17, y - 7, cx + 14.5, y + 14); ctx.closePath()
	paint(grad(0, y - 11, 0, y + 14, "#232a4c", "#0b0d18"), "#5266a4", 1.4)
	ctx.beginPath(); ctx.moveTo(cx - f * 3, y - 10); ctx.quadraticCurveTo(cx - f * 14, y - 18 + sway * 0.4, cx - f * 22, y - 12 + sway); ctx.quadraticCurveTo(cx - f * 13, y - 9, cx - f * 5, y - 6); ctx.closePath()
	paint("#e8eefc", OUT, 1)
	ln([cx - f * 4, y - 8, cx - f * 20, y - 12 + sway], "#6a7aaa", 1)
	inkGlass(cx + f * 2, y + 4, 10.5, 10.5, head_level, low, t)
	oval(cx + f * 2, y + 4, 10.5, 10.5, null, "#d4e2f8", 1.6)
	var blink = 0.15 if fposmod(t, 3.7) < 0.12 else 1.0
	oval(cx + f * 5, y + 4, 4.4, 4.4 * blink, "#ffd166")
	if blink > 0.5:
		oval(cx + f * 5.8, y + 4, 1.4, 3, "#4a2a08")
		ctx.fillStyle = "#fffbe8"; circ(cx + f * 4, y + 2.4, 1.3)
	eye(cx + f * 5, y + 4, 10, rgba(255, 200, 90, 0.55))
	if A != null and A.type == "heal":
		var hx = cx + f * 12; var hy = y + 4 - minf(1.0, A.t * 4) * 6
		oval(hx, hy, 5.5, 5.5, grad(0, hy - 5, 0, hy + 5, "#ffb347", "#c4561a"), OUT)
		box(hx - 2, hy - 10, 4, 5, 1, "#a07850", OUT, 0.8)
		eye(hx, hy, 40, rgba(255, 150, 60, 0.6))
	# quill blade
	var sx = cx + f * 4; var sy = y + 18; var ang = pp.swAng
	var L = 82.0 if (A != null and A.get("heavy", false)) else 71.0
	swingTrail(pp, sx, sy, L - 6, A, Color(0.78, 0.86, 1.0), 20, Color(0.46, 0.34, 1.0))
	ctx.save(); ctx.translate(sx, sy); ctx.rotate(ang)
	box(-6, -2.4, 12, 4.8, 2, "#5a3c16", OUT, 1)
	for gx in [-4, 0]: ln([gx, -2, gx + 2, 2], "#c9a24a", 1)
	shp([8, -3.4, L - 12, -3, L, 0, L - 12, 3, 8, 3.4], grad(0, -4, 0, 4, "#ffffff", "#7e8ca4"), OUT, 1.2)
	ln([10, 0, L - 12, 0], "#5a6880", 1.2)
	shp([L - 13, -2, L, 0, L - 13, 2], "#141a2e")
	box(5, -7, 3.5, 14, 1.5, grad(0, -7, 0, 7, "#f0d27a", "#8a6a2a"), OUT, 1)
	var bt = pp.get("buffT", 0.0)
	if bt > 0:  # Q: ink creeps from the guard to the tip, then drips off as the buff runs out
		var cover = clampf((7.0 - bt) / 0.35, 0, 1) * clampf(bt / 0.6, 0, 1)
		var end = 8 + (L - 8) * cover
		ctx.beginPath(); ctx.moveTo(8, -4.4); ctx.lineTo(end - 4, -3.8)
		for q in range(4): ctx.lineTo(end - 4 - q * (end - 12) / 4.0, 3.8 + (2.5 + sin(t * 3 + q) * 1.2) * float(q % 2 == 0))
		ctx.lineTo(8, 4.4); ctx.closePath(); paint("#0b0f24", rgba(110, 140, 255, 0.8), 1)
		ln([11, -2.4, maxf(11.0, end - 8), -2.4], rgba(150, 175, 255, 0.7), 1.1)
	ctx.restore()
	if pp.get("buffT", 0.0) > 0: eye(sx + cos(ang) * L * 0.7, sy + sin(ang) * L * 0.7, 18, rgba(80, 110, 255, 0.35))
	ctx.restore()

# ===================================================================== foes
func drawEnemy(e) -> void:
	if classic: super(e); return
	var x = e.x - cam.x; var cx = x + e.w / 2; var fy = e.y + e.h; var fl = e.flash > 0; var f = e.dir; var y = e.y
	if x < -150 or x > VW + 150: return
	ctx.save(); ctx.lineCap = "round"
	if e.t == "h": husk(e, cx, y, fy, f, fl)
	elif e.t == "a": archer(e, cx, y, fy, f, fl)
	else: wraith(e, cx, y, f, fl)
	ctx.restore()
	drawEnemyBar(e, cx, y)

func husk(e, cx, y, fy, f, fl) -> void:
	var walking = e.st == "chase" or e.st == "idle"
	var st = sin(e.ph * 9) * 5 if walking else 0.0
	var by = y + (absf(cos(e.ph * 9)) * 1.2 if walking else sin(e.ph * 2) * 0.7)
	for s in [-1, 1]:
		ln([cx + s * 5, fy - 17, cx + s * 5 + s * -st, fy - 3], cc("#2a2420", fl), 5)
		for q in range(3): ln([cx + s * 5 - 3, fy - 12 + q * 3, cx + s * 5 + 3, fy - 10 + q * 3], cc("#6a5c48", fl), 1)
		box(cx + s * 5 + s * -st - 4 + f * 2, fy - 4.5, 9, 4.5, 1.5, cc("#241c16", fl), OUT, 1)
	ctx.beginPath(); ctx.moveTo(cx - 13, by + 14); ctx.lineTo(cx + 13, by + 14); ctx.lineTo(cx + 15, fy - 11)
	for i in range(6): ctx.lineTo(cx + 15 - (i + 0.5) * 5, fy - 11 + (8 if i % 2 == 0 else 1))
	ctx.lineTo(cx - 15, fy - 11); ctx.closePath()
	paint("#f4efe6" if fl else grad(cx - 14, 0, cx + 14, 0, "#2e2822", "#55493c", "#241f1a"), OUT, 1.4)
	for dx in [-8, 1, 9]: ln([cx + dx, by + 30, cx + dx + 2, fy - 12], rgba(0, 0, 0, 0.45), 1.2)
	shp([cx - f * 9, by + 31, cx - f * 2, by + 32, cx - f * 4, by + 39], cc("#6b5a3c", fl), OUT, 0.8)
	box(cx - 13, by + 28, 26, 4, 1.5, cc("#6a5030", fl), OUT, 1)
	ln([cx + f * 3, by + 31, cx + f * 5, by + 40], cc("#8a6a40", fl), 1.6)
	box(cx - 9, by + 15, 18, 13, 3, "#f4efe6" if fl else grad(0, by + 15, 0, by + 28, "#767c88", "#363a44"), OUT, 1.2)
	ln([cx, by + 17, cx, by + 27], rgba(0, 0, 0, 0.5), 1)
	ln([cx - 6, by + 18, cx - 2, by + 23, cx - 5, by + 26], rgba(0, 0, 0, 0.55), 1)
	oval(cx - f * 8, by + 17, 9, 7, cc("#6a707c", fl), OUT)
	shp([cx - f * 11, by + 11, cx - f * 15, by + 4, cx - f * 6, by + 11], cc("#8d877c", fl), OUT, 1)
	ctx.fillStyle = "#c8c4b8"; circ(cx - f * 9, by + 17, 1.1); circ(cx - f * 5, by + 19, 1.1)
	ctx.beginPath(); ctx.moveTo(cx - 11, by + 15); ctx.quadraticCurveTo(cx - 14, by - 8, cx + f * 6, by - 5); ctx.quadraticCurveTo(cx + 13, by + 2, cx + 11, by + 15); ctx.lineTo(cx + 6, by + 12); ctx.lineTo(cx - 4, by + 16); ctx.closePath()
	paint("#f4efe6" if fl else grad(0, by - 6, 0, by + 15, "#4a4136", "#231e18"), OUT, 1.4)
	oval(cx + f * 3, by + 6, 6, 6.8, "#07060a")
	oval(cx + f * 3.5, by + 8.5, 3.6, 3.4, rgba(150, 140, 118, 0.55))
	for i in range(3): ln([cx + f * 3.5 - 2 + i * 2, by + 9.5, cx + f * 3.5 - 2 + i * 2, by + 11.5], "#07060a", 0.9)
	ctx.fillStyle = "#ff9a70"; circ(cx + f * 5.5, by + 5, 1.3); circ(cx + f * 1.5, by + 5, 1.1)
	eye(cx + f * 4, by + 6, 10, rgba(255, 90, 60, 0.95) if e.st == "wind" else rgba(255, 120, 80, 0.6), "#ff9a70")
	var ax = cx + f * 6; var ay = by + 20; var ang = e.arm if f > 0 else PI - e.arm
	ctx.save(); ctx.translate(ax, ay); ctx.rotate(ang)
	ln([-2, 0, 8, 0], cc("#3d3630", fl), 7)
	box(4, -2.4, 10, 4.8, 1.5, cc("#4a3a2a", fl), OUT, 1)
	box(13, -6, 3, 12, 1, cc("#7a6a4a", fl), OUT, 1)
	shp([16, -4, 34, -6, 46, -3, 42, 5, 37, 2, 33, 5, 16, 4], "#f4efe6" if fl else grad(0, -6, 0, 5, "#c2bcae", "#6a655c"), OUT, 1.2)
	ln([18, -2, 42, -3], rgba(255, 255, 255, 0.55), 0.9)
	ctx.fillStyle = "#6a3a1e"; circ(24, 1, 2); circ(36, -2, 1.4)
	ctx.restore()
	oval(ax, ay, 3.2, 3.2, cc("#8a806c", fl), OUT, 1)
	if e.st == "swing":
		ctx.save(); ctx.globalCompositeOperation = "lighter"; ctx.strokeStyle = rgba(255, 180, 140, 0.4); ctx.lineWidth = 11; ctx.beginPath()
		ctx.arc(ax, ay, 40, -1.6 if f > 0 else PI + 1.6, 1.2 if f > 0 else PI - 1.2, f < 0); ctx.stroke(); ctx.restore()

func archer(e, cx, y, fy, f, fl) -> void:
	# quiver on the back
	ctx.save(); ctx.translate(cx - f * 11, y + 18); ctx.rotate(-f * 0.35)
	for i in range(3):
		ln([-3 + i * 3, -6, -3 + i * 3, -16 - i], "#a89a80", 1.2)
		shp([-5 + i * 3, -15 - i, -3 + i * 3, -21 - i, -1 + i * 3, -15 - i], cc("#b8442e", fl))
	box(-5, -8, 10, 22, 3, cc("#5a3a22", fl), OUT, 1.2)
	ln([-5, -3, 5, -3], "#c9a24a", 1.2)
	ctx.restore()
	for s in [-1, 1]:
		ln([cx + s * 4, fy - 15, cx + s * 6, fy - 3], cc("#22201c", fl), 4.2)
		box(cx + s * 6 - 3.5 + f * 1.5, fy - 4.5, 8, 4.5, 1.5, cc("#3a2a1c", fl), OUT, 1)
	var sw = sin(e.ph * 2.5) * 1.2
	ctx.beginPath(); ctx.moveTo(cx, y - 7); ctx.quadraticCurveTo(cx - 17, y + 6, cx - 15, fy - 8)
	for i in range(6): ctx.lineTo(cx - 15 + (i + 0.5) * 5 + sw, fy - 8 - (7 if i % 2 == 0 else 1))
	ctx.lineTo(cx + 15, fy - 8); ctx.quadraticCurveTo(cx + 17, y + 6, cx, y - 7); ctx.closePath()
	paint("#f4efe6" if fl else grad(cx - 15, 0, cx + 15, 0, "#26301f", "#46583a", "#1c2418"), OUT, 1.4)
	shp([cx - 13, y + 16, cx, y + 24, cx + 13, y + 16, cx + 9, y + 12, cx, y + 17, cx - 9, y + 12], cc("#59693f", fl), OUT, 1)
	ln([cx - f * 8, y + 17, cx + f * 7, y + 31], cc("#6a4a2a", fl), 3)
	ctx.fillStyle = "#e0b650"; circ(cx, y + 24, 2)
	box(cx - 10, y + 30, 20, 3.5, 1, cc("#4a3420", fl), OUT, 0.8)
	oval(cx + f * 3, y + 7, 6.2, 7, "#06070a")
	box(cx + f * 3 - 5.5, y + 8.5, 11, 5, 2, cc("#3a4a30", fl), OUT, 0.8)
	ctx.fillStyle = "#c8ffb0"; circ(cx + f * 5.5, y + 5.6, 1.3); circ(cx + f * 1.5, y + 5.6, 1.1)
	ctx.beginPath(); ctx.moveTo(cx - 9, y + 3); ctx.quadraticCurveTo(cx, y - 11, cx + 9, y + 3); paint(null, cc("#6a7c4c", fl), 2.2)
	eye(cx + f * 4, y + 7, 9, rgba(190, 255, 160, 0.6), "#c8ffb0")
	var aiming = e.st == "aim"
	var pull = clampf(1 - e.stT / 1.0, 0, 1) if aiming else 0.0
	var bx = cx + f * 12; var by = y + 20
	var a0 = -1.25 if f > 0 else PI + 1.25
	var a1 = 1.25 if f > 0 else PI - 1.25
	ctx.beginPath(); ctx.arc(bx - f * 10, by, 19, a0, a1, f < 0); paint(null, OUT, 5.5)
	ctx.beginPath(); ctx.arc(bx - f * 10, by, 19, a0, a1, f < 0); paint(null, cc("#7a5430", fl), 3.4)
	ctx.beginPath(); ctx.arc(bx - f * 10, by, 20, a0 + f * 0.2, a1 - f * 0.2, f < 0); paint(null, rgba(255, 220, 160, 0.5), 0.9)
	var tipx = bx - f * 10 + f * cos(1.25) * 19
	for dy in [-18, 18]:
		ctx.fillStyle = "#c9a24a"; circ(tipx, by + dy, 2)
	box(bx + f * 9 - 2.5, by - 5, 5, 10, 1.5, "#3a2414", OUT, 0.8)
	ln([tipx, by - 18, bx - f * (pull * 13), by, tipx, by + 18], "#e4dcc4", 1)
	if aiming:
		var nock = bx - f * pull * 13
		ln([nock, by, bx + f * 21, by], "#a89a80", 2.2)
		shp([bx + f * 27, by, bx + f * 19, by - 3.5, bx + f * 19, by + 3.5], "#dfe4ee", OUT, 0.8)
		shp([nock, by, nock - f * 5, by - 4, nock + f * 3, by], "#b8442e")
		shp([nock, by, nock - f * 5, by + 4, nock + f * 3, by], "#b8442e")
		if pull > 0.6: eye(bx + f * 22, by, 12, rgba(255, 240, 200, 0.5))
	oval(bx - f * pull * 13, by, 3, 3, cc("#8a7a5c", fl), OUT, 1)

func wraith(e, cx, y, _f, fl) -> void:
	var flap = sin(e.ph * 20); var dive = e.st == "dive"
	var amp = 0.3 if dive else 1.0
	ctx.save(); ctx.globalCompositeOperation = "lighter"
	for s in [-1, 1]:
		ctx.glowE(cx + s * 15, y + 10 - flap * 3, 24, 11 + flap * 6 * amp, Color(1, 1, 1, 0.9) if fl else rgba(255, 140, 60, 0.45))
	ctx.restore()
	for s in [-1, 1]:
		var lift = flap * 7 * amp
		ctx.beginPath(); ctx.moveTo(cx + s * 3, y + 9); ctx.quadraticCurveTo(cx + s * 16, y - 8 - lift, cx + s * 28, y + 1 - lift); ctx.quadraticCurveTo(cx + s * 22, y + 12, cx + s * 4, y + 15); ctx.closePath()
		paint(rgba(255, 150, 70, 0.85) if not fl else "#ffffff", "#5a2410", 1.2)
		ctx.beginPath(); ctx.moveTo(cx + s * 3, y + 15); ctx.quadraticCurveTo(cx + s * 20, y + 17 + lift * 0.4, cx + s * 17, y + 28 + lift * 0.4); ctx.quadraticCurveTo(cx + s * 7, y + 27, cx + s * 2, y + 19); ctx.closePath()
		paint(rgba(200, 80, 40, 0.8), "#5a2410", 1.2)
		for tip in [[26, 1], [19, -4], [20, 10]]: ln([cx + s * 4, y + 12, cx + s * tip[0], y + tip[1] - lift * 0.7], rgba(90, 30, 10, 0.7), 0.9)
		oval(cx + s * 18, y + 2 - lift * 0.6, 3.4, 3, "#2a1008")
		ctx.fillStyle = "#ffe2a0"; circ(cx + s * 18, y + 2 - lift * 0.6, 1.4)
	oval(cx, y + 19, 6.5, 10, cc("#241812", fl), OUT, 1.2)
	for i in range(3): ln([cx - 5, y + 16 + i * 4, cx + 5, y + 16 + i * 4], rgba(255, 150, 60, 0.9 - i * 0.2), 1.6)
	oval(cx, y + 8, 7, 6.5, cc("#2e2018", fl), OUT, 1.2)
	for s in [-1, 1]:
		ctx.fillStyle = "#ffd27a"; circ(cx + s * 3, y + 8, 2.2)
		ctx.fillStyle = "#fff6d8"; circ(cx + s * 2.6, y + 7.4, 0.8)
		ctx.beginPath(); ctx.moveTo(cx + s * 2, y + 3); ctx.quadraticCurveTo(cx + s * 8, y - 7, cx + s * 13, y - 4); paint(null, "#3a2818", 1.5)
		ctx.fillStyle = "#ff9a40"; circ(cx + s * 13, y - 4, 1.8)
	eye(cx, y + 10, 30, rgba(255, 130, 50, 0.55))

# ===================================================================== bosses
func drawMorgrim(b) -> void:
	if classic: super(b); return
	var x = b.x - cam.x; var cx = x + b.w / 2; var fy = b.y + b.h; var y = b.y; var f = b.dir; var fl = b.flash > 0
	if x < -300 or x > VW + 300: return
	var crouch = 6 if (b.st == "slamW" or b.st == "sweepW") else (10 if (b.st == "stun" or b.st == "stagger") else 0)
	var walk = sin(b.ph * (16 if b.st == "charge" else 7)) * 6 if (b.st == "walk" or b.st == "charge") else 0.0
	var rage = b.phase == 2
	ctx.save(); ctx.lineCap = "round"
	# cape
	var sway = sin(b.ph * 3) * 5
	for layer in [["#3a1418", 0.0], ["#561c20", 14.0]]:
		var k = layer[1]
		ctx.beginPath(); ctx.moveTo(cx - f * 10, y + 30 + crouch)
		ctx.quadraticCurveTo(cx - f * (74 - k), y + 70, cx - f * (68 - k) + sway, fy - 6 - k * 0.3)
		for i in range(7): ctx.lineTo(cx - f * (68 - k) + f * (i + 0.5) * (11 - k * 0.3) + sway, fy - 6 - k * 0.3 - (16 if i % 2 == 0 else 1))
		ctx.lineTo(cx + f * 10, y + 40); ctx.closePath()
		paint(cc(layer[0], fl), OUT, 1.5)
	# legs, knee plates, boots
	for s in [-1, 1]:
		var lx = cx + s * 16 - s * -walk
		box(lx - 10, fy - 42, 20, 36, 5, "#f4efe6" if fl else grad(lx - 10, 0, lx + 10, 0, "#24262e", "#4a4e5a", "#1e2026"), OUT, 1.6)
		oval(lx, fy - 27, 11, 8, cc("#5c606e", fl), OUT, 1.4)
		shp([lx - 4, fy - 30, lx, fy - 39, lx + 4, fy - 30], cc("#8a8e9c", fl), OUT, 1)
		box(lx - 15 + f * 3, fy - 12, 30, 12, 3, cc("#4a4e5a", fl), OUT, 1.6)
		for q in [-8, 0, 8]:
			ctx.fillStyle = "#a8acba"; circ(lx + f * 3 + q, fy - 6, 1.5)
	# breastplate with the engraved bell
	var ty = y + 28 + crouch
	shp([cx - 48, ty + 8, cx - 30, ty + 2, cx + 30, ty + 2, cx + 48, ty + 8, cx + 36, fy - 34, cx - 36, fy - 34], "#f4efe6" if fl else grad(cx - 46, 0, cx + 46, 0, "#2c2e37", "#6a6f7e", "#202229"), OUT, 2.2)
	ln([cx - 40, ty + 12, cx - 30, fy - 38], rgba(255, 255, 255, 0.18), 2.5)
	ln([cx, ty + 6, cx, fy - 36], rgba(0, 0, 0, 0.35), 1.5)
	ctx.beginPath(); ctx.moveTo(cx - 13, ty + 40); ctx.quadraticCurveTo(cx - 10, ty + 18, cx, ty + 17); ctx.quadraticCurveTo(cx + 10, ty + 18, cx + 13, ty + 40); ctx.closePath()
	paint(grad(0, ty + 17, 0, ty + 40, "#d9b05a", "#6a4a1a"), "#2a1c0a", 1.5)
	oval(cx, ty + 43, 3, 3, "#d9b05a", "#2a1c0a", 1)
	for i in range(5):
		oval(cx - 34 + i * 17, ty + 11, 3, 3, "#1a1c22")
		ctx.fillStyle = "#9a9eac"; circ(cx - 34.6 + i * 17, ty + 10.4, 1)
	for i in range(9): oval(cx - 32 + i * 8, ty + 50 + sin(i * 0.55) * 9, 4.4, 3, null, "#8a8070", 2)
	box(cx - 38, fy - 40, 76, 9, 3, cc("#3a2a1a", fl), OUT, 1.5)
	box(cx - 8, fy - 42, 16, 13, 3, "#c9a24a", "#4a3410", 1.4)
	for i in range(5): shp([cx - 36 + i * 15, fy - 31, cx - 24 + i * 15, fy - 31, cx - 30 + i * 15, fy - 18], cc("#454956", fl), OUT, 1.2)
	# layered pauldrons with spikes
	for s in [-1, 1]:
		var px = cx + s * 43
		shp([px - 6, ty + 1, px + s * 6, ty - 18, px + 8, ty + 1], cc("#a8acba", fl), OUT, 1.4)
		oval(px, ty + 14, 19, 12, cc("#3e414c", fl), OUT, 1.6)
		oval(px, ty + 8, 18, 11, "#f4efe6" if fl else grad(0, ty - 3, 0, ty + 19, "#7a7f8e", "#3a3d47"), OUT, 1.6)
		ctx.strokeStyle = "#c9a24a"; ctx.lineWidth = 1.4; ctx.beginPath(); ctx.arc(px, ty + 8, 11, PI + 0.3, TAU - 0.3); ctx.stroke()
		ln([px, ty + 22, px + sin(b.ph * 4 + s) * 3, ty + 32], "#6a5a30", 1.5)
		var bx2 = px + sin(b.ph * 4 + s) * 3
		shp([bx2 - 5, ty + 40, bx2 - 2, ty + 32, bx2 + 2, ty + 32, bx2 + 5, ty + 40], "#b8873c", "#3a2810", 1)
	# bell helmet
	var hy = y + crouch
	ctx.beginPath(); ctx.moveTo(cx - 34, hy + 40); ctx.quadraticCurveTo(cx - 27, hy + 30, cx - 23, hy + 6); ctx.quadraticCurveTo(cx, hy - 15, cx + 23, hy + 6); ctx.quadraticCurveTo(cx + 27, hy + 30, cx + 34, hy + 40); ctx.closePath()
	paint("#f4efe6" if fl else grad(cx - 30, 0, cx + 30, 0, "#5a3f1c", "#e0ab52", "#3e2a10"), OUT, 2.2)
	ln([cx - 16, hy + 8, cx - 20, hy + 30], rgba(255, 240, 190, 0.6), 3)
	for dy in [8, 15]: ln([cx - 22 - (dy - 8) * 0.3, hy + dy, cx + 22 + (dy - 8) * 0.3, hy + dy], "#6a4a1a", 1.5)
	for i in range(7): ln([cx - 18 + i * 6, hy + 9.5, cx - 16 + i * 6, hy + 13.5], "#f0d080", 1)
	box(cx - 36, hy + 35, 72, 8, 3, cc("#4a3414", fl), OUT, 1.6)
	ln([cx - 32, hy + 37, cx + 32, hy + 37], "#d9b05a", 1.2)
	oval(cx, hy - 12, 6, 6, null, cc("#8a6424", fl), 3.5)
	box(cx - 22, hy + 18, 44, 10, 4, "#050405", "#6a4a1a", 1.4)
	for i in range(4): ln([cx - 12 + i * 8, hy + 18, cx - 12 + i * 8, hy + 28], "#6a4a1a", 1.2)
	ln([cx + 8, hy - 3, cx + 2, hy + 9, cx + 11, hy + 17], "#1a1006", 2.2)
	if rage:
		ctx.save(); ctx.globalCompositeOperation = "lighter"
		var pc = rgba(255, 120, 40, 0.7 + 0.3 * sin(b.ph * 8))
		ln([cx + 8, hy - 3, cx + 2, hy + 9, cx + 11, hy + 17], pc, 1.4)
		ln([cx - 20, ty + 20, cx - 12, ty + 34, cx - 22, ty + 46], pc, 2)
		ctx.restore()
	var angry = rage or b.st in ["sweepW", "slamW", "chargeW"]
	for q in [[8, 4.0], [-6, 3.0]]:
		ctx.fillStyle = "#ffb08a" if angry else "#ffd0a0"; circ(cx + f * q[0], hy + 23, q[1] * 0.7)
	eye(cx + f * 8, hy + 23, 26 if angry else 16, rgba(255, 90, 40, 0.95) if angry else rgba(255, 170, 90, 0.7), "#ffb08a" if angry else "#ffd0a0")
	eye(cx - f * 6, hy + 23, 20 if angry else 12, rgba(255, 90, 40, 0.8) if angry else rgba(255, 170, 90, 0.5), "#ffb08a" if angry else "#ffd0a0")
	# arm and clapper club
	var sx = cx + f * 36; var sy = ty + 14; var ang = b.club if f > 0 else PI - b.club
	ctx.save(); ctx.translate(sx, sy); ctx.rotate(ang)
	box(-7, -9, 28, 18, 7, cc("#454956", fl), OUT, 1.6)
	box(16, -8, 14, 16, 4, cc("#6a6f7e", fl), OUT, 1.6)
	box(28, -5.5, 76, 11, 3, cc("#3a2a1c", fl), OUT, 1.6)
	ln([32, -2.5, 96, -2.5], "#7a5a38", 1.4)
	for q in [40, 62, 84]: box(q, -7, 6, 14, 1.5, "#8a8070", OUT, 1)
	for a in range(8):
		var an = a * TAU / 8 + 0.2
		var d = Vector2(cos(an), sin(an))
		var n = d.orthogonal() * 5
		shp([116 + d.x * 20 + n.x, d.y * 20 + n.y, 116 + d.x * 31, d.y * 31, 116 + d.x * 20 - n.x, d.y * 20 - n.y], cc("#9a9eac", fl), OUT, 1.2)
	oval(116, 0, 23, 23, "#f4efe6" if fl else grad(100, -20, 132, 20, "#f0c878", "#a8793a", "#4a2e10"), OUT, 2)
	oval(116, 0, 14, 14, null, "#5a3a14", 2)
	ctx.fillStyle = rgba(255, 244, 200, 0.8); circ(108, -9, 4)
	ctx.restore()
	oval(sx, sy, 11, 11, cc("#5c606e", fl), OUT, 1.6)
	if b.st == "sweep":
		ctx.save(); ctx.globalCompositeOperation = "lighter"; ctx.strokeStyle = rgba(255, 170, 90, 0.4); ctx.lineWidth = 28; ctx.beginPath()
		ctx.arc(sx, sy, 112, -2.3 if f > 0 else PI + 2.3, b.club if f > 0 else PI - b.club, f < 0); ctx.stroke(); ctx.restore()
	if b.st == "stun" or b.st == "stagger": stunstars(cx, hy - 28, b.ph)
	ctx.restore()

func drawBook(b) -> void:
	if classic: super(b); return
	var x = b.x - cam.x; var cx = x + b.w / 2; var cy = b.y + b.h / 2; var fl = b.flash > 0; var t = b.ph
	if x < -300 or x > VW + 300: return
	var hgt = 15 * T - (b.y + b.h); var k = clampf(1 - hgt / 400, 0.2, 1)
	ctx.fillStyle = rgba(0, 0, 0, 0.45 * k); ell(cx, 15 * T - 2, 70 * k, 9 * k)
	var closed = b.st in ["recover", "stagger", "swoop"]
	var op = 0.12 if closed else (1.0 if b.st in ["volley", "spiral", "rainW", "roar", "intro"] else 0.75)
	var flap = 0.0 if closed else sin(t * (7 if b.st == "hover" else 12)) * 14 * op
	var W = 64 * op + 6; var H = 74.0; var p2 = b.phase == 2
	ctx.save()
	# ribbon bookmarks behind
	for r in [[-10, "#8a1e24", 0.0], [8, "#c9a24a", 1.7]]:
		ctx.beginPath(); ctx.moveTo(cx + r[0], cy + H / 2); ctx.quadraticCurveTo(cx + r[0] + sin(t * 3 + r[2]) * 14, cy + H / 2 + 26, cx + r[0] + sin(t * 3 + r[2] + 1) * 10, cy + H / 2 + 48)
		paint(null, r[1], 4)
	# leather covers with brass corners
	for sd in [-1, 1]:
		var ox = cx + sd * (W + 10)
		shp([cx, cy - H / 2 - 6, ox, cy - H / 2 - 6 - flap, ox, cy + H / 2 + 6 - flap, cx, cy + H / 2 + 6], cc("#561812" if p2 else "#46201a", fl), OUT, 2.2)
		shp([cx + sd * 4, cy - H / 2 - 2, cx + sd * (W + 6), cy - H / 2 - 2 - flap, cx + sd * (W + 6), cy + H / 2 + 2 - flap, cx + sd * 4, cy + H / 2 + 2], null, rgba(201, 162, 74, 0.55), 1)
		for cyy in [cy - H / 2 - 6 - flap, cy + H / 2 + 6 - flap]:
			var dn = 15 if cyy < cy else -15
			shp([ox, cyy, ox - sd * 16, cyy, ox, cyy + dn], grad(0, cyy, 0, cyy + dn, "#f0d27a", "#8a6a2a"), OUT, 1.2)
			ctx.fillStyle = "#fff1b8"; circ(ox - sd * 4, cyy + dn * 0.28, 1.6)
	# page stack and pages
	for sd in [-1, 1]:
		for edge in range(3, 0, -1):
			ln([cx + sd * (W + edge * 2.2), cy - H / 2 - flap + edge, cx + sd * (W + edge * 2.2), cy + H / 2 - flap - edge], "#c8b88c" if edge % 2 == 0 else "#a8956a", 1.6)
		var pg = ctx.createLinearGradient(cx, 0, cx + sd * W, 0); pg.addColorStop(0, "#9c8862"); pg.addColorStop(0.2, "#f6ecd0"); pg.addColorStop(1, "#ddcca4")
		ctx.beginPath(); ctx.moveTo(cx, cy - H / 2); ctx.quadraticCurveTo(cx + sd * W * 0.5, cy - H / 2 - 8 - flap * 0.5, cx + sd * W, cy - H / 2 - flap); ctx.lineTo(cx + sd * W, cy + H / 2 - flap); ctx.quadraticCurveTo(cx + sd * W * 0.5, cy + H / 2 - 5 - flap * 0.5, cx, cy + H / 2); ctx.closePath()
		paint("#ffffff" if fl else pg, "#5a4628", 1.2)
		if op > 0.5:
			for i in range(7):
				var yy = cy - H / 2 + 11 + i * 9
				var from = 9.0
				while from < (W - 10) * (0.65 + hsh(i, sd + 3) * 0.35):
					var seg = 4 + hsh(i, int(from) + sd) * 9
					var q = from / W
					ln([cx + sd * from, yy - flap * q, cx + sd * (from + seg), yy - flap * (q + seg / W)], rgba(60, 40, 24, 0.55), 1.2)
					from += seg + 4
			oval(cx + sd * W * 0.72, cy + H * 0.26 - flap * 0.7, 7, 7, null, rgba(138, 30, 36, 0.8), 1.4)
		if p2 and not closed:
			ctx.save(); ctx.globalCompositeOperation = "lighter"
			ln([cx + sd * W, cy - H / 2 - flap, cx + sd * W, cy + H / 2 - flap], rgba(255, 120, 40, 0.5 + 0.3 * sin(t * 9)), 3)
			for i in range(4):
				var ph = fposmod(t * 1.4 + i * 0.25, 1.0)
				ctx.fillStyle = rgba(255, 160, 60, 1 - ph); circ(cx + sd * (W - 4 + i * 2), cy + H / 2 - flap - ph * H, 2.4 * (1 - ph) + 0.6)
			ctx.restore()
	# spine
	box(cx - 6, cy - H / 2 - 8, 12, H + 16, 4, "#f4efe6" if fl else grad(cx - 6, 0, cx + 6, 0, "#1e0c08", "#5a2a20", "#1e0c08"), OUT, 1.6)
	for yy in [cy - H / 2 - 3, cy - H / 4, cy + H / 4, cy + H / 2 + 3]:
		box(cx - 8, yy - 2.5, 16, 5, 1.5, "#c9a24a", "#4a3410", 1)
	# the eye drawn in ink
	if not closed:
		var ex = cx + clampf((P.x + P.w / 2 - b.x - b.w / 2) / 40, -8, 8); var ey = cy + clampf((P.y - b.y) / 60, -5, 5)
		var angr = b.st in ["volley", "spiral", "rainW", "swoopW"]
		for i in range(9):
			var a = PI + 0.25 + i * (PI - 0.5) / 8.0
			ln([cx + cos(a) * 30, cy + sin(a) * 17, cx + cos(a) * 41, cy + sin(a) * 27], "#1a1210", 2)
		ctx.beginPath(); ctx.moveTo(cx - 36, cy); ctx.quadraticCurveTo(cx, cy - 29, cx + 36, cy); ctx.quadraticCurveTo(cx, cy + 29, cx - 36, cy); paint("#1a1210")
		ctx.beginPath(); ctx.moveTo(cx - 29, cy); ctx.quadraticCurveTo(cx, cy - 22, cx + 29, cy); ctx.quadraticCurveTo(cx, cy + 22, cx - 29, cy); paint("#f6ecd0")
		for v in [[-27, -2, -15, -5], [27, 2, 16, 5], [-24, 3, -14, 5]]: ln([cx + v[0], cy + v[1], cx + v[2], cy + v[3]], rgba(180, 40, 40, 0.8), 1)
		oval(ex, ey, 11.5, 11.5, "#ff5a2a" if p2 else "#7a5ae0", "#2a1448", 2)
		oval(ex, ey, 7, 7, "#ffa05a" if p2 else "#b090ff")
		oval(ex, ey, 3, 8.5, "#0a0608")
		ctx.fillStyle = "#ffffff"; circ(ex - 4, ey - 4, 2.2); circ(ex + 3.5, ey + 3.5, 1)
		eye(ex, ey, 46 if angr else 28, rgba(255, 110, 50, 0.8) if p2 else rgba(160, 120, 255, 0.75))
		ctx.save(); ctx.globalCompositeOperation = "lighter"
		for i in range(4):
			var a2 = t * 1.2 + i * TAU / 4
			var gx = cx + cos(a2) * 92; var gy = cy + sin(a2) * 34
			var rc = rgba(255, 140, 70, 0.75) if p2 else rgba(170, 140, 255, 0.7)
			ln([gx - 4, gy - 5, gx + 4, gy - 1, gx - 2, gy + 2, gx + 3, gy + 6], rc, 1.8)
			oval(gx, gy, 8, 8, null, Color(rc.r, rc.g, rc.b, 0.3), 1)
		ctx.restore()
	else:
		box(cx - 18, cy - 7, 36, 14, 4, "#c9a24a", "#4a3410", 1.4)
		oval(cx, cy, 4, 4, "#4a3410")
	var cl = cx + sin(t * 3 + 1) * 6
	for i in range(4): oval(cx + (cl - cx) * i / 3.0, cy + H / 2 + 12 + i * 7, 2.6, 4, null, "#b8903a", 1.6)
	oval(cl, cy + H / 2 + 42, 5.5, 5.5, "#c9a24a", "#4a3410", 1.4)
	if b.st == "stagger": stunstars(cx, b.y - 20, t)
	if not closed and randf() < 0.15: burst(b.x + b.w / 2 + rnd(-W, W), cy + rnd(-30, 30), "#e2d3ae", 1, 40, 0.8, {"g": 60.0})
	ctx.restore()

func drawStatueBody(b) -> void:
	if classic: super(b); return
	var x = b.x - cam.x; var cx = x + b.w / 2; var fy = b.y + b.h; var y = b.y; var f = b.dir; var fl = b.flash > 0; var awake = b.st != "dormant"; var p2 = b.phase == 2
	if x < -300 or x > VW + 300: return
	ctx.save()
	# wings: rows of stone feathers
	for sd in [-1, 1]:
		for row in [[7, 62.0, "#55554f"], [5, 46.0, "#6c6c66"], [3, 30.0, "#85857e"]]:
			for i in range(row[0]):
				var q = float(i) / row[0]
				var bx = cx + sd * (18 + q * row[1] * 0.75)
				var by = y + 30 + q * 24 - sin(q * PI) * 14
				var lenf = 34 + (1 - q) * 18
				ctx.beginPath(); ctx.moveTo(bx - 4, by); ctx.quadraticCurveTo(bx + sd * 12, by + lenf * 0.4, bx + sd * 5, by + lenf); ctx.quadraticCurveTo(bx - sd * 3, by + lenf * 0.6, bx - 4, by); ctx.closePath()
				paint(cc(row[2], fl), rgba(20, 20, 18, 0.8), 1)
	# stepped pedestal
	box(cx - 56, fy - 8, 112, 8, 2, cc("#4e4e4a", fl), OUT, 1.5)
	box(cx - 48, fy - 16, 96, 9, 2, cc("#66665f", fl), OUT, 1.5)
	ln([cx - 46, fy - 14.5, cx + 46, fy - 14.5], "#9c9c94", 1.5)
	ln([cx - 20, fy - 15, cx - 13, fy - 8, cx - 18, fy - 1], "#2a2a28", 1.2)
	# layered robe
	ctx.beginPath(); ctx.moveTo(cx - 25, y + 46); ctx.quadraticCurveTo(cx - 42, y + 100, cx - 47, fy - 16); ctx.lineTo(cx + 47, fy - 16); ctx.quadraticCurveTo(cx + 42, y + 100, cx + 25, y + 46); ctx.closePath()
	paint("#f4efe6" if fl else stone_grad(cx, y + 40, fy), OUT, 2)
	for dx in [-30, -18, -5, 9, 22, 33]:
		ctx.beginPath(); ctx.moveTo(cx + dx * 0.55, y + 62); ctx.quadraticCurveTo(cx + dx * 0.95, y + 100, cx + dx * 1.3, fy - 18); paint(null, rgba(30, 30, 28, 0.6), 2.4)
		ctx.beginPath(); ctx.moveTo(cx + dx * 0.55 + 3, y + 64); ctx.quadraticCurveTo(cx + dx * 0.95 + 4, y + 100, cx + dx * 1.3 + 5, fy - 18); paint(null, rgba(210, 210, 200, 0.28), 1.4)
	shp([cx - 27, y + 56, cx - 17, y + 54, cx + 26, y + 98, cx + 18, y + 105], cc("#8e8a72", fl), OUT, 1.2)
	box(cx - 27, y + 66, 54, 8, 3, cc("#8c8c84", fl), OUT, 1.4)
	oval(cx, y + 70, 6, 6, "#b8a86a", OUT, 1.2)
	ctx.fillStyle = "#dff4ff"; circ(cx, y + 70, 2.4)
	# torso, shoulders, halo
	if awake:
		var halo = rgba(255, 150, 70, 0.8) if p2 else rgba(190, 225, 255, 0.7)
		oval(cx + f * 2, y + 14, 27, 27, null, halo, 2)
		for i in range(12):
			var a = i * TAU / 12 + b.ph * 0.4
			ln([cx + f * 2 + cos(a) * 27, y + 14 + sin(a) * 27, cx + f * 2 + cos(a) * 34, y + 14 + sin(a) * 34], halo, 1.6)
	oval(cx, y + 52, 28, 18, "#f4efe6" if fl else stone_grad(cx, y + 20, y + 70), OUT, 1.8)
	for sd in [-1, 1]:
		oval(cx + sd * 23, y + 48, 11, 9, cc("#90908a", fl), OUT, 1.4)
		oval(cx + sd * 23, y + 48, 5, 4, null, "#b8a86a", 1.4)
	# hood and mask
	ctx.beginPath(); ctx.moveTo(cx - 21, y + 44); ctx.quadraticCurveTo(cx - 24, y + 5, cx + f * 4, y); ctx.quadraticCurveTo(cx + 24, y + 5, cx + 21, y + 44); ctx.lineTo(cx + 8, y + 36); ctx.lineTo(cx - 8, y + 36); ctx.closePath()
	paint("#f4efe6" if fl else grad(cx - 22, 0, cx + 22, 0, "#a4a49c", "#85857e", "#585852"), OUT, 2)
	oval(cx + f * 3, y + 26, 12.5, 14.5, "#1a1a1a")
	oval(cx + f * 3, y + 28, 9, 12, cc("#b6b6ac", fl), "#4a4a46", 1.2)
	ln([cx + f * 3, y + 25, cx + f * 4, y + 32, cx + f * 2, y + 33], "#6a6a62", 1.2)
	ln([cx + f * 3 - 3, y + 36, cx + f * 3 + 3, y + 36], "#55554f", 1.4)
	for s in [-1, 1]:
		ln([cx + f * 3 + s * 6, y + 24, cx + f * 3 + s * 2, y + 25], "#2a2a28", 2)
		ln([cx + f * 3 + s * 4.5, y + 27, cx + f * 3 + s * 5, y + 38], rgba(40, 40, 38, 0.6), 1)
	shp([cx + f * 4 - 8, y + 9, cx + f * 4 - 4, y + 3, cx + f * 4, y + 8, cx + f * 4 + 4, y + 3, cx + f * 4 + 8, y + 9], "#b8a86a", OUT, 1)
	# moss
	ctx.fillStyle = rgba(80, 104, 60, 0.8); ell(cx - 17, y + 13, 7, 3); ell(cx + 31, fy - 30, 10, 3.5); ell(cx - 38, fy - 19, 8, 3)
	for q in [[-17, 14], [31, -29]]:
		var by2 = y + q[1] if q[1] > 0 else fy + q[1]
		ln([cx + q[0], by2, cx + q[0] - 2, by2 + 9], rgba(80, 104, 60, 0.8), 1.4)
	if awake:
		ctx.save(); ctx.globalCompositeOperation = "lighter"
		var crack = rgba(255, 140, 60, 0.7 + 0.3 * sin(b.ph * 8)) if p2 else rgba(150, 210, 255, 0.55)
		ln([cx - 6, y + 46, cx - 12, y + 70, cx - 4, y + 88, cx - 14, y + 120, cx - 10, y + 132], crack, 2.8 if p2 else 1.7)
		ln([cx + 14, y + 60, cx + 22, y + 90, cx + 14, y + 112], crack, 2.2 if p2 else 1.4)
		ln([cx - 12, y + 70, cx - 22, y + 82], crack, 1.2)
		if p2:
			ln([cx - 20, y + 30, cx - 8, y + 18], crack, 2); ln([cx + 30, y + 100, cx + 38, y + 128], crack, 2)
		ctx.restore()
		var charging = b.st in ["beamW", "beamF", "rocksW"]
		for q in [f * 6.5, f * -1.5]:
			ctx.fillStyle = "#ffb08a" if p2 else "#dff4ff"; circ(cx + f * 0.5 + q, y + 26, 1.8)
		eye(cx + f * 6, y + 26, 30 if charging else 16, rgba(255, 120, 50, 0.9) if p2 else rgba(160, 220, 255, 0.85), "#ffb08a" if p2 else "#dff4ff")
		eye(cx + f * 6 - 8 * f, y + 26, 22 if charging else 12, rgba(255, 120, 50, 0.7) if p2 else rgba(160, 220, 255, 0.6), "#ffb08a" if p2 else "#dff4ff")
	# orb hand
	var orbY = ((15 * T - 81) if b.high else (15 * T - 19)) if (b.st == "beamW" or b.st == "beamF") else y + 70
	var ox = cx + f * 34
	ctx.lineCap = "round"
	ln([cx + f * 14, y + 50, ox, orbY], OUT, 12)
	ln([cx + f * 14, y + 50, ox, orbY], cc("#7e7e78", fl), 8.5)
	oval(ox, orbY, 11, 11, "#f4efe6" if fl else grad(ox - 9, orbY - 9, ox + 9, orbY + 9, "#d4d4cc", "#5a5a54"), OUT, 1.6)
	oval(ox, orbY, 16, 6, null, "#b8a86a", 1.4)
	ctx.fillStyle = "#dff4ff"; circ(ox, orbY, 3.4)
	if b.st == "beamW" or b.st == "beamF": eye(ox, orbY, 40, rgba(255, 190, 120, 0.85))
	# the great stone sword
	var sx = cx - f * 16; var sy = y + 48; var ang = b.arm if f > 0 else PI - b.arm
	ctx.save(); ctx.translate(sx, sy); ctx.rotate(ang)
	box(-16, -5, 24, 10, 3, cc("#5a5a56", fl), OUT, 1.4)
	oval(-17, 0, 6, 6, "#b8a86a", OUT, 1.4)
	shp([6, -19, 14, -17, 14, 17, 6, 19, 9, 0], cc("#8c8c84", fl), OUT, 1.6)
	ctx.fillStyle = "#dff4ff"; circ(10.5, 0, 2.6)
	shp([14, -9, 118, -7, 136, 0, 118, 7, 14, 9], "#ffffff" if fl else grad(0, -9, 0, 9, "#c8c8c0", "#8a8a84", "#4e4e4a"), OUT, 1.8)
	ln([20, 0, 112, 0], "#55554f", 3)
	ln([22, -5.5, 116, -4.5], rgba(255, 255, 255, 0.45), 1.2)
	for q in range(6): ln([30 + q * 13, -2, 34 + q * 13, 2, 37 + q * 13, -1], "#dff4ff" if awake else "#3a3a38", 1)
	shp([60, -9, 66, -4, 72, -8], "#3a3a38"); shp([90, 8, 95, 3, 98, 8], "#3a3a38")
	ctx.restore()
	oval(sx, sy, 6, 6, cc("#90908a", fl), OUT, 1.4)
	if b.st == "stagger": stunstars(cx, y - 20, b.ph)
	ctx.restore()

# ===================================================================== props and pickups
func drawTorch(t) -> void:
	if classic: super(t); return
	var x = t.x - cam.x; var y = t.y
	if x < -60 or x > VW + 60: return
	var f = sin(stateT * 13 + t.ph) * 2 + sin(stateT * 7.3 + t.ph) * 1.5
	box(x - 6, y + 14, 12, 18, 2, "#26222a", OUT, 1)
	ctx.fillStyle = "#8a8070"; circ(x - 3, y + 18, 1.2); circ(x + 3, y + 28, 1.2)
	box(x - 3, y + 2, 6, 24, 2, "#4a3424", OUT, 1)
	ctx.beginPath(); ctx.moveTo(x - 6, y + 22); ctx.quadraticCurveTo(x - 14, y + 18, x - 10, y + 9); paint(null, "#3a332c", 2)
	shp([x - 11, y - 1, x + 11, y - 1, x + 6, y + 11, x - 6, y + 11], grad(x - 11, 0, x + 11, 0, "#2c2824", "#6a6054", "#221e1a"), OUT, 1.2)
	box(x - 12, y - 3, 24, 4, 1.5, "#8a7a54", OUT, 1)
	flameShape(x, y - 5, 8.5, 22 + f * 2, sin(stateT * 5 + t.ph) * 3, rgba(255, 90, 20, 0.55))
	flameShape(x, y - 5, 6.5, 18 + f * 1.5, sin(stateT * 6 + t.ph) * 2.4, "#ff7a1a")
	flameShape(x, y - 4, 4, 12 + f, sin(stateT * 7 + t.ph) * 1.6, "#ffc24a")
	flameShape(x, y - 3, 2, 6, 0, "#fff2c0")
	for i in range(2):
		var ph = fposmod(stateT * 0.9 + t.ph + i * 0.5, 1.0)
		ctx.fillStyle = rgba(255, 190, 90, 1 - ph); circ(x + sin(ph * 8 + i) * 6, y - 22 - ph * 22, 1.3)

func drawShrine(s) -> void:
	if classic: super(s); return
	var x = s.x - cam.x; var y = s.y
	if x < -120 or x > VW + 120: return
	box(x - 30, y - 8, 60, 8, 2, "#33363f", OUT, 1.2)
	box(x - 24, y - 17, 48, 10, 2, "#454955", OUT, 1.2)
	box(x - 19, y - 28, 38, 12, 2, grad(0, y - 28, 0, y - 16, "#666b78", "#3e424c"), OUT, 1.2)
	ln([x - 17, y - 26.5, x + 17, y - 26.5], "#969cac", 1.2)
	box(x - 4, y - 112, 8, 86, 2, grad(x - 4, 0, x + 4, 0, "#22242c", "#52566a", "#1a1c22"), OUT, 1)
	for yy in [y - 96, y - 60, y - 36]: box(x - 6, yy, 12, 5, 1.5, "#8a7550", OUT, 0.8)
	ctx.beginPath(); ctx.moveTo(x, y - 108); ctx.quadraticCurveTo(x + 27, y - 124, x + 24, y - 96); paint(null, "#2a2c33", 5)
	ctx.beginPath(); ctx.arc(x - 6, y - 110, 6, 0.4, 4.6); paint(null, "#2a2c33", 2.5)
	var lx = x + 24; var ly = y - 90
	shp([lx - 13, ly + 1, lx, ly - 9, lx + 13, ly + 1], "#2e3038", OUT, 1.2)
	box(lx - 10, ly + 1, 20, 24, 2, rgba(255, 190, 90, 0.18) if s.lit else rgba(20, 20, 26, 0.8), "#2a2c33", 2)
	if s.lit:
		var f = sin(stateT * 10) * 1.5
		flameShape(lx, ly + 18, 5, 14 + f, sin(stateT * 4) * 1.5, "#ff8a2a")
		flameShape(lx, ly + 19, 3, 9 + f * 0.5, 0, "#ffd166")
		flameShape(lx, ly + 20, 1.5, 4, 0, "#fff6d8")
	else:
		box(lx - 3, ly + 15, 6, 9, 1, "#8a7a5a", OUT, 0.8)
	for dx in [-4, 4]: ln([lx + dx, ly + 1, lx + dx, ly + 25], "#2a2c33", 1.2)
	box(lx - 11, ly + 24, 22, 5, 1.5, "#8a7550", OUT, 1)
	ctx.fillStyle = "#8a7550"; circ(lx, ly + 32, 2.4)
	var sig = "#e8b870" if s.lit else "#7a6e58"
	oval(x, y - 22, 4.5, 4.5, null, sig, 1.4)
	ln([x - 11, y - 22, x + 11, y - 22], sig, 1.2); ln([x, y - 27, x, y - 17], sig, 1.2)
	if state == "play" and absf(P.x + P.w / 2 - s.x) < 50 and absf(P.y + P.h - s.y) < 20 and P.act == null: prompt(x, y - 150, "↑  Rasten")

func drawDoor() -> void:
	if classic: super(); return
	var d = exitDoor; var x = d.x - cam.x
	if x < -200 or x > VW + 100: return
	var mx = x + d.w / 2; var ay = d.y + 30; var bot = d.y + d.h
	ctx.beginPath(); ctx.moveTo(x - 18, bot); ctx.lineTo(x - 18, ay); ctx.arc(mx, ay, d.w / 2 + 18, PI, 0); ctx.lineTo(x + d.w + 18, bot); ctx.closePath()
	paint("#3a3d47", OUT, 2)
	for i in range(1, 8):
		var a = PI + i * PI / 8
		ln([mx + cos(a) * (d.w / 2 + 1), ay + sin(a) * (d.w / 2 + 1), mx + cos(a) * (d.w / 2 + 18), ay + sin(a) * (d.w / 2 + 18)], "#1c1e25", 1.5)
	for yy in range(int(ay), int(bot), 22):
		ln([x - 18, yy, x, yy], "#1c1e25", 1.5); ln([x + d.w, yy, x + d.w + 18, yy], "#1c1e25", 1.5)
	shp([mx - 8, ay - d.w / 2 - 20, mx + 8, ay - d.w / 2 - 20, mx + 5, ay - d.w / 2 + 2, mx - 5, ay - d.w / 2 + 2], "#8a7550", OUT, 1.4)
	ctx.beginPath(); ctx.moveTo(x, bot); ctx.lineTo(x, ay); ctx.arc(mx, ay, d.w / 2, PI, 0); ctx.lineTo(x + d.w, bot); ctx.closePath()
	paint(grad(0, d.y, 0, bot, "#fff8e0", "#e6c47a") if bossDead else "#46301f", OUT, 2)
	if bossDead:
		ctx.save(); ctx.globalCompositeOperation = "lighter"
		for i in range(5):
			var px = x + 8 + i * 16 + sin(stateT * 1.5 + i) * 5
			ln([px, d.y + 12, px + (i - 2) * 6, bot], rgba(255, 245, 210, 0.25 + 0.15 * sin(stateT * 3 + i)), 5)
		ctx.restore()
	else:
		for i in range(1, 5): ln([x + i * 16, d.y + 8, x + i * 16, bot], "#22160c", 2.4)
		for i in range(5): ln([x + 5 + i * 16, d.y + 30, x + 7 + i * 16, bot - 20], rgba(150, 110, 70, 0.35), 1.2)
		for yy in [d.y + 56, d.y + 108]:
			box(x + 2, yy, d.w - 4, 10, 2, "#5a5448", OUT, 1.4)
			for i in range(6):
				ctx.fillStyle = "#c8c0a8"; circ(x + 10 + i * 12, yy + 5, 1.8)
		oval(mx + 18, d.y + 90, 7, 8, null, "#c9a24a", 2.4)

func drawPickup(b) -> void:
	if classic: super(b); return
	var x = b.x + 8 - cam.x
	if x < -40 or x > VW + 40: return
	var y = b.y + 8 + sin(b.ph * 2.5) * 4
	var r = 11.0 + sin(b.ph * 4) * 1.2
	starPath(x, y, r); paint("#6fc4ff", "#0e2050", 1.4)
	starPath(x, y, r * 0.45); paint("#eaf8ff")
	eye(x, y, 26, rgba(90, 180, 255, 0.55))

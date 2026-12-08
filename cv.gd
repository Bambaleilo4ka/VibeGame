class_name Cv
extends RefCounted
## Minimal Canvas2D look-alike on top of RenderingServer (so the JS drawing code ports 1:1).

class Grad:
	var lin := true
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var r0 := 0.0
	var r1 := 0.0
	var st: Array = []
	func addColorStop(o: float, c) -> void:
		st.append([o, Color(c) if c is String else c])
	func sample(t: float) -> Color:
		if st.is_empty(): return Color(0, 0, 0, 0)
		if t <= st[0][0]: return st[0][1]
		for i in range(1, st.size()):
			if t <= st[i][0]:
				var p = st[i - 1]
				var q = st[i]
				var d = q[0] - p[0]
				return p[1].lerp(q[1], 0.0 if d <= 0.0 else (t - p[0]) / d)
		return st[st.size() - 1][1]

var root: RID
var pool: Array = []
var used := 0
var cur: RID
var seg_kind := -1
var z := 0
var multi := true
var add_mat: RID
var glow_tex: RID
var font: Font
var font_i: Font

var tf := Transform2D.IDENTITY
var add := false
var clipp = null
var fans := {}
var stack: Array = []
var paths: Array = []
var sub = null
var fsize := 16
var talign := 0
var spacing := 0.0
var italic := false

var fillStyle = Color.BLACK:
	set(v): fillStyle = _pc(v)
var strokeStyle = Color.BLACK:
	set(v): strokeStyle = _pc(v)
var lineWidth := 1.0
var lineCap := "butt"
var globalAlpha := 1.0
var globalCompositeOperation := "source-over":
	set(v):
		globalCompositeOperation = v
		add = (v == "lighter")
var textAlign := "left":
	set(v):
		textAlign = v
		talign = 1 if v == "center" else (2 if v == "right" else 0)

func _init(root_rid: RID, additive_mat: RID, glow_rid: RID, f: Font, fi: Font) -> void:
	root = root_rid; add_mat = additive_mat; glow_tex = glow_rid; font = f; font_i = fi

func begin() -> void:
	for i in range(used):
		RenderingServer.canvas_item_clear(pool[i])
		RenderingServer.canvas_item_set_visible(pool[i], false)
	used = 0; z = 0; seg_kind = -1; stack.clear(); tf = Transform2D.IDENTITY
	globalAlpha = 1.0; add = false; globalCompositeOperation = "source-over"; clipp = null; tint = Color.WHITE
	paths.clear(); sub = null

func _new_seg(mat: RID) -> RID:
	if used >= pool.size():
		var it = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(it, root)
		pool.append(it)
	cur = pool[used]; used += 1; z = mini(z + 1, 3900)
	RenderingServer.canvas_item_set_z_index(cur, z)
	RenderingServer.canvas_item_set_visible(cur, true)
	RenderingServer.canvas_item_set_material(cur, mat)
	return cur

func _item() -> RID:
	if not multi: return cur
	var k = 1 if add else 0
	if seg_kind != k:
		_new_seg(add_mat if add else RID())
		seg_kind = k
	return cur

func shader_rect(mat: RID, r: Rect2) -> void:
	if not multi: return
	var it = _new_seg(mat)
	RenderingServer.canvas_item_add_rect(it, r, Color.WHITE)
	seg_kind = -2

var ccache := {}
func _pc(v):
	if v is String:
		if ccache.has(v): return ccache[v]
		var s: String = v
		var c: Color
		if s.begins_with("rgb"):
			var p = s.substr(s.find("(") + 1, s.length() - s.find("(") - 2).split(",")
			c = Color(float(p[0]) / 255.0, float(p[1]) / 255.0, float(p[2]) / 255.0, float(p[3]) if p.size() > 3 else 1.0)
		else:
			c = Color(s)
		ccache[v] = c
		return c
	return v

var tint := Color.WHITE  # multiplies every colour drawn (used to darken ink-slowed enemies)
func _c(c: Color) -> Color:
	return Color(c.r * tint.r, c.g * tint.g, c.b * tint.b, c.a * globalAlpha)

# ---------------- state ----------------
func save() -> void:
	stack.append([tf, fillStyle, strokeStyle, lineWidth, lineCap, globalAlpha, add, clipp, fsize, talign, spacing, italic])
func restore() -> void:
	if stack.is_empty(): return
	var s = stack.pop_back()
	tf = s[0]; fillStyle = s[1]; strokeStyle = s[2]; lineWidth = s[3]; lineCap = s[4]; globalAlpha = s[5]; add = s[6]; clipp = s[7]
	globalCompositeOperation = "lighter" if add else "source-over"
	fsize = s[8]; talign = s[9]; spacing = s[10]; italic = s[11]
func translate(x, y) -> void: tf = tf * Transform2D(0.0, Vector2(x, y))
func rotate(a) -> void: tf = tf * Transform2D(a, Vector2.ZERO)
func scale(x, y) -> void: tf = tf * Transform2D(Vector2(x, 0), Vector2(0, y), Vector2.ZERO)

# ---------------- gradients ----------------
func createLinearGradient(x0, y0, x1, y1) -> Grad:
	var g = Grad.new(); g.lin = true; g.a = Vector2(x0, y0); g.b = Vector2(x1, y1); return g
func createRadialGradient(x0, y0, r0, x1, y1, r1) -> Grad:
	var g = Grad.new(); g.lin = false; g.a = Vector2(x1, y1); g.r0 = r0; g.r1 = r1; return g

# ---------------- path ----------------
func beginPath() -> void:
	paths.clear(); sub = null
func _start(p: Vector2) -> void:
	sub = {"p": PackedVector2Array([p]), "closed": false, "convex": false, "ell": null, "lazy": null}
	paths.append(sub)
func moveTo(x, y) -> void: _start(tf * Vector2(x, y))
func lineTo(x, y) -> void:
	var p = tf * Vector2(x, y)
	if sub == null: _start(p)
	else: sub.p.append(p)
func closePath() -> void:
	if sub != null: sub.closed = true
func quadraticCurveTo(cx, cy, x, y) -> void:
	var p = tf * Vector2(cx, cy)
	var e = tf * Vector2(x, y)
	if sub == null: _start(p)
	var s: Vector2 = sub.p[sub.p.size() - 1]
	for i in range(1, 9):
		var t = i / 8.0
		sub.p.append(s * (1 - t) * (1 - t) + p * 2 * (1 - t) * t + e * t * t)
func ellipse(cx, cy, rx, ry, rot, a0, a1, ccw := false) -> void:
	var delta: float
	if not ccw:
		delta = TAU if a1 - a0 >= TAU else fposmod(a1 - a0, TAU)
	else:
		delta = -TAU if a0 - a1 >= TAU else -fposmod(a0 - a1, TAU)
	var fresh = sub == null
	if fresh and absf(delta) >= TAU - 0.001:
		_start(tf * Vector2(cx + rx, cy))
		sub.convex = true
		sub.ell = tf * Transform2D(rot, Vector2(cx, cy)) * Transform2D(Vector2(rx, 0), Vector2(0, ry), Vector2.ZERO)
		sub.lazy = [cx, cy, rx, ry, rot, a0, delta, tf]
		return
	var sc = tf.get_scale()
	var rr = maxf(rx * absf(sc.x), ry * absf(sc.y))
	var n = clampi(int(absf(delta) * rr / 6.0) + 4, 8, 48)
	for i in range(n + 1):
		var a = a0 + delta * i / n
		var v = Vector2(cos(a) * rx, sin(a) * ry).rotated(rot) + Vector2(cx, cy)
		var p = tf * v
		if sub == null: _start(p)
		else: sub.p.append(p)
func arc(cx, cy, r, a0, a1, ccw := false) -> void: ellipse(cx, cy, r, r, 0.0, a0, a1, ccw)
func rect(x, y, w, h) -> void:
	_start(tf * Vector2(x, y)); sub.p.append(tf * Vector2(x + w, y)); sub.p.append(tf * Vector2(x + w, y + h)); sub.p.append(tf * Vector2(x, y + h)); sub.closed = true; sub.convex = true
	sub = null
func roundRect(x, y, w, h, r) -> void:
	r = minf(r, minf(w, h) / 2.0)
	_start(tf * Vector2(x + r, y))
	for c in [[x + w - r, y + r, -PI / 2], [x + w - r, y + h - r, 0.0], [x + r, y + h - r, PI / 2], [x + r, y + r, PI]]:
		for i in range(5):
			var a = c[2] + i * (PI / 2) / 4.0
			sub.p.append(tf * Vector2(c[0] + cos(a) * r, c[1] + sin(a) * r))
	sub.closed = true; sub.convex = true; sub = null

# ---------------- emit ----------------
func _fan(n: int) -> PackedInt32Array:
	if fans.has(n): return fans[n]
	var idx = PackedInt32Array()
	for i in range(1, n - 1): idx.append_array(PackedInt32Array([0, i, i + 1]))
	fans[n] = idx
	return idx
func _emit(p: PackedVector2Array, cols: PackedColorArray, convex := false) -> void:
	if p.size() < 3: return
	if convex:
		RenderingServer.canvas_item_add_triangle_array(_item(), _fan(p.size()), p, cols)
		return
	var idx = Geometry2D.triangulate_polygon(p)
	if idx.is_empty():
		var h = Geometry2D.convex_hull(p)
		if h.size() > 1: h.remove_at(h.size() - 1)
		if h.size() < 3: return
		idx = PackedInt32Array()
		for i in range(1, h.size() - 1): idx.append_array(PackedInt32Array([0, i, i + 1]))
		p = h
		var cc = cols[0]
		cols = PackedColorArray()
		for i in range(p.size()): cols.append(cc)
	RenderingServer.canvas_item_add_triangle_array(_item(), idx, p, cols)

func _flat(p: PackedVector2Array, c: Color, convex := false) -> void:
	var cols = PackedColorArray()
	cols.resize(p.size()); cols.fill(_c(c))
	_emit(p, cols, convex)

func _fill_poly(poly: PackedVector2Array, convex := false) -> void:
	if poly.size() < 3: return
	if convex and clipp == null and fillStyle is Color:
		_flat(poly, fillStyle, true); return
	var polys: Array = [poly]
	if clipp != null: polys = Geometry2D.intersect_polygons(poly, clipp)
	for p in polys:
		if fillStyle is Color:
			_flat(p, fillStyle)
		else:
			var g: Grad = fillStyle
			if g.lin:
				var a = tf * g.a
				var b = tf * g.b
				var d = b - a
				var l2 = maxf(d.length_squared(), 0.0001)
				if g.st.size() <= 2:
					var cols = PackedColorArray()
					for v in p: cols.append(_c(g.sample((v - a).dot(d) / l2)))
					_emit(p, cols)
				else:
					var tmin = 1e9
					var tmax = -1e9
					for v in p:
						var t = (v - a).dot(d) / l2
						tmin = minf(tmin, t); tmax = maxf(tmax, t)
					if tmax - tmin < 0.001:
						_flat(p, g.sample(tmin))
					else:
						var n = 10
						var perp = d.orthogonal().normalized() * 20000.0
						for k in range(n):
							var t0 = tmin + (tmax - tmin) * k / n
							var t1 = tmin + (tmax - tmin) * (k + 1) / n
							if k == 0: t0 -= 1.0
							if k == n - 1: t1 += 1.0
							var q = PackedVector2Array([a + d * t0 - perp, a + d * t1 - perp, a + d * t1 + perp, a + d * t0 + perp])
							for pp in Geometry2D.intersect_polygons(p, q):
								_flat(pp, g.sample((tmin + (tmax - tmin) * (k + 0.5) / n)))
			else:
				_flat(p, g.sample(0.35))

func _mat(s) -> void:
	if s.lazy == null: return
	var L = s.lazy
	s.lazy = null
	var t0 = tf
	tf = L[7]
	var rr = maxf(L[2] * absf(tf.get_scale().x), L[3] * absf(tf.get_scale().y))
	var n = clampi(int(TAU * rr / 6.0) + 4, 8, 48)
	var pts = PackedVector2Array()
	for i in range(n):
		var a = L[5] + L[6] * i / n
		pts.append(tf * (Vector2(cos(a) * L[2], sin(a) * L[3]).rotated(L[4]) + Vector2(L[0], L[1])))
	s.p = pts
	tf = t0
func _unit_circle(t: Transform2D, c: Color) -> void:
	var it = _item()
	RenderingServer.canvas_item_add_set_transform(it, t)
	RenderingServer.canvas_item_add_circle(it, Vector2.ZERO, 1.0, c)
	RenderingServer.canvas_item_add_set_transform(it, Transform2D.IDENTITY)
func fill() -> void:
	for s in paths:
		if s.ell != null and clipp == null and fillStyle is Color:
			_unit_circle(s.ell, _c(fillStyle))
			continue
		_mat(s)
		_fill_poly(s.p, s.convex)
func fillRect(x, y, w, h) -> void:
	if fillStyle is Color and clipp == null and absf(tf.x.y) < 0.0001 and absf(tf.y.x) < 0.0001:
		var p0 = tf * Vector2(x, y)
		var p1 = tf * Vector2(x + w, y + h)
		RenderingServer.canvas_item_add_rect(_item(), Rect2(p0, p1 - p0).abs(), _c(fillStyle))
		return
	if fillStyle is Grad and fillStyle.lin and clipp == null and absf(tf.x.y) < 0.0001 and absf(tf.y.x) < 0.0001:
		var g: Grad = fillStyle
		var a = tf * g.a
		var b = tf * g.b
		var p0 = tf * Vector2(x, y)
		var p1 = tf * Vector2(x + w, y + h)
		var r = Rect2(p0, p1 - p0).abs()
		var vert = absf(a.x - b.x) < 0.001
		var hor = absf(a.y - b.y) < 0.001
		if (vert or hor) and not (vert and hor):
			var lo = r.position.y if vert else r.position.x
			var hi = r.end.y if vert else r.end.x
			var a0 = a.y if vert else a.x
			var d = (b.y - a.y) if vert else (b.x - a.x)
			var ts = [lo]
			for s in g.st:
				var v = a0 + d * s[0]
				if v > lo + 0.01 and v < hi - 0.01: ts.append(v)
			ts.append(hi)
			ts.sort()
			var pts = PackedVector2Array()
			var cols = PackedColorArray()
			var idx = PackedInt32Array()
			for i in range(ts.size()):
				var t = (ts[i] - a0) / d if absf(d) > 0.0001 else 0.0
				var c = _c(g.sample(t))
				if vert:
					pts.append(Vector2(r.position.x, ts[i])); pts.append(Vector2(r.end.x, ts[i]))
				else:
					pts.append(Vector2(ts[i], r.position.y)); pts.append(Vector2(ts[i], r.end.y))
				cols.append(c); cols.append(c)
				if i > 0:
					var k = (i - 1) * 2
					idx.append_array(PackedInt32Array([k, k + 1, k + 2, k + 1, k + 3, k + 2]))
			RenderingServer.canvas_item_add_triangle_array(_item(), idx, pts, cols)
			return
	_fill_poly(PackedVector2Array([tf * Vector2(x, y), tf * Vector2(x + w, y), tf * Vector2(x + w, y + h), tf * Vector2(x, y + h)]), true)

func _lw() -> float:
	var s = tf.get_scale()
	return lineWidth * (absf(s.x) + absf(s.y)) * 0.5
func _line(p: PackedVector2Array, closed: bool) -> void:
	if p.size() < 2: return
	var pts = p
	if closed: pts = p.duplicate(); pts.append(p[0])
	var c = _c(strokeStyle if strokeStyle is Color else strokeStyle.sample(0.5))
	var cols = PackedColorArray()
	cols.resize(pts.size()); cols.fill(c)
	var w = maxf(_lw(), 1.0)
	RenderingServer.canvas_item_add_polyline(_item(), pts, cols, w, true)
	if lineCap == "round" and w >= 3.0 and not closed:
		RenderingServer.canvas_item_add_circle(_item(), pts[0], w / 2.0, c)
		RenderingServer.canvas_item_add_circle(_item(), pts[pts.size() - 1], w / 2.0, c)
func stroke() -> void:
	for s in paths:
		_mat(s)
		_line(s.p, s.closed or s.ell != null)
func strokeRect(x, y, w, h) -> void:
	_line(PackedVector2Array([tf * Vector2(x, y), tf * Vector2(x + w, y), tf * Vector2(x + w, y + h), tf * Vector2(x, y + h)]), true)
func clip() -> void:
	if paths.is_empty(): return
	_mat(paths[0])
	var poly: PackedVector2Array = paths[0].p
	if clipp != null:
		var r = Geometry2D.intersect_polygons(poly, clipp)
		clipp = r[0] if r.size() > 0 else PackedVector2Array([Vector2(-1e5, -1e5), Vector2(-1e5, -1e5 + 1), Vector2(-1e5 + 1, -1e5)])
	else:
		clipp = poly

# ---------------- text / textures ----------------
func setfont(size: float, ital := false) -> void:
	fsize = int(size); italic = ital
func measure(s: String) -> float:
	var f = font_i if italic else font
	if absf(spacing) < 0.01: return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var w = 0.0  # letter-spaced text is drawn glyph by glyph, so measure it the same way
	for ch in s: w += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + spacing
	return w
func fillText(s: String, x, y) -> void:
	var f = font_i if italic else font
	var w = measure(s)
	var px = x - (w / 2.0 if talign == 1 else (w if talign == 2 else 0.0))
	var asc = f.get_ascent(fsize)
	var dsc = f.get_descent(fsize)
	var base = y + (asc - dsc) / 2.0
	var c = _c(fillStyle if fillStyle is Color else fillStyle.sample(0.5))
	var p = tf * Vector2(px, base)
	if absf(spacing) < 0.01:
		f.draw_string(_item(), p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, c)
	else:
		for ch in s:
			f.draw_string(_item(), p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, c)
			p.x += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + spacing

func glow(x, y, r, c: Color) -> void:
	glowE(x, y, r, r, c)
func glowE(x, y, rx, ry, c: Color) -> void:
	var s = tf.get_scale()
	var p = tf * Vector2(x, y)
	RenderingServer.canvas_item_add_texture_rect(_item(), Rect2(p.x - rx * s.x, p.y - ry * s.y, rx * 2 * s.x, ry * 2 * s.y), glow_tex, false, _c(c))
func image(tex: RID, dst: Rect2, src := Rect2()) -> void:
	if src.size == Vector2.ZERO:
		RenderingServer.canvas_item_add_texture_rect(_item(), dst, tex, false, _c(Color.WHITE))
	else:
		RenderingServer.canvas_item_add_texture_rect_region(_item(), dst, tex, src, _c(Color.WHITE))
func tiled(tex: RID, dst: Rect2, c: Color) -> void:
	RenderingServer.canvas_item_add_texture_rect(_item(), dst, tex, true, _c(c))

func dot(x, y, r) -> void:
	if clipp == null and fillStyle is Color:
		var sc = tf.get_scale()
		RenderingServer.canvas_item_add_circle(_item(), tf * Vector2(x, y), r * (absf(sc.x) + absf(sc.y)) * 0.5, _c(fillStyle))
	else:
		beginPath(); arc(x, y, r, 0, 7); fill()
func fillEllipse(cx, cy, rx, ry) -> void:
	beginPath(); ellipse(cx, cy, rx, ry, 0, 0, 7); fill()

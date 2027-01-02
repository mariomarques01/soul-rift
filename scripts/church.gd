class_name Church extends Node3D
## A Igreja Abandonada: nave em tempestade. Três sinos erguem as cordas e chamam o Sineiro.
## Coordenadas locais: o altar-mor e a arena ficam na origem; o caçador entra pelo sul (+Z).

const START := Vector3(0, 0, 43.6)
const S := 46.0             # fundo sul
const N := -14.0            # parede do altar
const W := 11.0             # metade da largura
const A := 6.6              # fileira de colunas
const GATE := 10.5
const BELLS := [Vector3(-9.2, 0, 35.0), Vector3(9.2, 0, 24.5), Vector3(-9.2, 0, 14.5)]
const BOXES := [Vector3(10.1, 0, 36.5), Vector3(-10.1, 0, 28.5), Vector3(-10.1, 0, 21.5), Vector3(10.1, 0, 31.0), Vector3(10.1, 0, 15.5)] # confessionários
const MOON := Color(.45, .62, 1.0)
const GOLD := Color(1.0, .68, .30)
const PALE := Color(.55, .78, 1.0)

var m: Mission
var rng := RandomNumberGenerator.new()
var solids: Array = []     # Rect2 no chão
var grid: AStarGrid2D
var pews: Array = []       # {pos, mm, i, body, used}
var bells: Array = []
var boxes: Array = []
var panes: Array = []      # {pos, n, mat, used}
var pools: Array = []
var lamps: Array = []
var lit := 0
var opened := false
var woke := false
var busy := false
var alive := 0
var done := Callable()
var ropes: Node3D
var gate: StaticBody3D
# relâmpago e congregação
var sun: DirectionalLight3D
var storm := 5.0
var bolt := 0.0
var crowd: Node3D
var heads: MultiMeshInstance3D
var seats: Array = []
var act := 0
var odd := 8.0
static var _kit := {}

static func build(mission: Mission, at: Vector3) -> Church:
	var g := Church.new(); g.m = mission; g.position = at; mission.add_child(g); g._make(); return g
func here() -> Vector3: return m.player.global_position - global_position

# ---- caminhos
## O que ocupa o piso, sem montar a cena (os testes usam).
func plan() -> void:
	for s in [-1, 1]:
		for z in range(12, 46, 6): solids.append(Rect2(A * s - .6, z - .6, 1.2, 1.2))
		for z in _rows(): solids.append(Rect2(1.7 if s > 0 else -5.7, z - .45, 4.0, .9))
	for b: Vector3 in BOXES: solids.append(Rect2(b.x - .9, b.z - 1.5, 1.8, 3.0))
	solids.append(Rect2(-2.2, -11.1, 4.4, 1.8)); grid = AStarGrid2D.new(); grid.region = Rect2i(-10, -13, 21, 59); grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; grid.update()
	for z in range(-13, 46): for x in range(-10, 11): for r: Rect2 in solids: if r.grow(.42).has_point(Vector2(x, z)): grid.set_point_solid(Vector2i(x, z)); break
static func _rows() -> Array: return [14.0, 16.0, 18.0, 20.0, 22.0, 27.0, 29.0, 31.0, 33.0, 35.0, 37.0]
func path(a: Vector3, b: Vector3) -> Vector3:
	var la := a - global_position; var lb := b - global_position; var s := Vector2i(clampi(roundi(la.x), -10, 10), clampi(roundi(la.z), -13, 45)); var e := Vector2i(clampi(roundi(lb.x), -10, 10), clampi(roundi(lb.z), -13, 45)); if s == e: return b
	var was := [grid.is_point_solid(s), grid.is_point_solid(e)]; grid.set_point_solid(s, false); grid.set_point_solid(e, false); var q := grid.get_id_path(s, e, true); grid.set_point_solid(s, was[0]); grid.set_point_solid(e, was[1])
	return global_position + Vector3(q[1].x, 0, q[1].y) if q.size() > 1 else b

# ---- cenário
func _make() -> void:
	rng.seed = 13; plan(); _walls(); _windows(); _pews(); _confess(); _chancel(); _stands(); _bells(); _ropes(); _people()
	sun = DirectionalLight3D.new(); sun.light_color = MOON; sun.light_energy = .0; sun.shadow_enabled = false; sun.rotation = Vector3(-.75, -.9, 0); add_child(sun)
	for z in [0, 20, 38]: var q := Mats.mesh(Mats.plane(), Mats.shader("mist", { color = Color(.20, .25, .36), amount = .22 }), Vector3(0, .28, z), self); q.scale = Vector3(W, 1, 11); q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _cube(s: SurfaceTool, size: Vector3, at: Vector3) -> void: var b := BoxMesh.new(); b.size = size; s.append_from(b, 0, Transform3D(Basis.IDENTITY, at))
static func _st() -> SurfaceTool: var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); return s
func _put(s: SurfaceTool, mt: Material, far := 0.0) -> MeshInstance3D: var q := Mats.mesh(s.commit(), mt, Vector3.ZERO, self); q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.visibility_range_end = far; return q
## Perfil da abóbada ogival: meia largura `w`, subida `h` a partir de 10,5 m.
static func _vault(t: float, w: float, h: float) -> Vector2: var u := absf(t); return Vector2(signf(t) * w * pow(u, .62), 10.5 + h * (1 - pow(u, 1.7)))
func _walls() -> void:
	var wall := Mats.room(3, Color(.115, .118, .135), Color(.215, .212, .225)); var flo := Mats.room(3, Color(.065, .064, .072), Color(.155, .15, .155)); var roof := Mats.room(4, Color(.055, .056, .068), Color(.10, .10, .115)); var trim := stone(); var rug := Mats.room(4, Color(.085, .012, .016), Color(.16, .022, .026)); var Y := Vector3.UP
	for k in 5: # cinco trechos, para a luz e o descarte por distância
		var z0 := N + 12.0 * k; var f := _st(); var w := _st(); var r := _st()
		Graveyard._quad(f, Vector3(-W, 0, z0), Vector3(W * 2, 0, 0), Vector3(0, 0, 12), Y)
		for s in [-1.0, 1.0]: Graveyard._quad(w, Vector3(W * s, 0, z0), Vector3(0, 0, 12), Y * 11, Vector3(-s, 0, 0))
		var za := maxf(z0, GATE); var zb := z0 + 12
		for q in [[z0, minf(zb, GATE), W, 5.5], [za, zb, A - .5, 4.2]]:
			if q[1] - q[0] < .1: continue
			for i in 12: var a := _vault(i / 6.0 - 1, q[2], q[3]); var b := _vault((i + 1) / 6.0 - 1, q[2], q[3]); var e := b - a; Graveyard._quad(r, Vector3(a.x, a.y, q[0]), Vector3(e.x, e.y, 0), Vector3(0, 0, q[1] - q[0]), Vector3(e.y, -e.x, 0).normalized())
		if zb > GATE: for s in [-1.0, 1.0]: Graveyard._quad(r, Vector3(minf(A * s, W * s), 8.2, za), Vector3(W - A, 0, 0), Vector3(0, 0, zb - za), Vector3.DOWN)
		_put(f, flo, 62); _put(w, wall, 62); _put(r, roof, 62)
	var e := _st() # cabeceiras e a parede onde a nave estreita
	Graveyard._quad(e, Vector3(-W, 0, N), Vector3(W * 2, 0, 0), Y * 16.5, Vector3(0, 0, 1)); Graveyard._quad(e, Vector3(-W, 0, S), Vector3(W * 2, 0, 0), Y * 16.5, Vector3(0, 0, -1))
	for s in [-1.0, 1.0]: Graveyard._quad(e, Vector3(minf(A * s, W * s), 8.2, GATE), Vector3(W - A, 0, 0), Y * 2.6, Vector3(0, 0, -1))
	for i in 12:
		var a := _vault(i / 6.0 - 1, W, 5.5); var b := _vault((i + 1) / 6.0 - 1, W, 5.5); var c := _vault(i / 6.0 - 1, A - .5, 4.2); var d := _vault((i + 1) / 6.0 - 1, A - .5, 4.2)
		for p in [a, b, d, a, d, c]: e.set_normal(Vector3(0, 0, -1)); e.add_vertex(Vector3(p.x, p.y, GATE))
	_put(e, wall)
	# arcadas entre as colunas, colunas e nervuras do teto
	var arc := _arcade(); var col := _column(); var rib := _ribs(A - .5, 4.2); var xa := []; var xc := []; var xr := []
	for z in range(12, 46, 6):
		for s in [-1, 1]: xc.append(Transform3D(Basis.IDENTITY, Vector3(A * s, 0, z))); if z < 42: xa.append(Transform3D(Basis.IDENTITY, Vector3(A * s, 0, z + 3)))
		xr.append(Transform3D(Basis.IDENTITY, Vector3(0, 0, z))); for s in [-1, 1]: Mats.collider(Vector3(1.15, 6, 1.15), Vector3(A * s, 3, z), self)
	_multi(arc, wall, xa, 0); _multi(col, trim, xc, 0); _multi(rib, trim, xr, 0); _multi(_ribs(W, 5.5), trim, [Transform3D(Basis.IDENTITY, Vector3(0, 0, 4)), Transform3D(Basis.IDENTITY, Vector3(0, 0, -5))], 0)
	var c := Mats.mesh(Mats.plane(), rug, Vector3(0, .02, 24.5), self); c.scale = Vector3(1.15, 1, 21); c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Mats.collider(Vector3(40, 1, 80), Vector3(0, -.5, 16), self); for s in [-1, 1]: Mats.collider(Vector3(1, 10, 62), Vector3((W + .5) * s, 5, 16), self)
	Mats.collider(Vector3(24, 10, 1), Vector3(0, 5, N - .5), self); Mats.collider(Vector3(24, 10, 1), Vector3(0, 5, S + .5), self)
	var dr := Node3D.new(); dr.position = Vector3(0, 0, S - .08); add_child(dr); Mats.box(Vector3(3.6, 4.6, .14), Mats.room(1, Color.BLACK, Color.BLACK, Color(.10, .06, .04)), Vector3(0, 2.3, 0), dr); Mats.box(Vector3(4.2, .3, .3), trim, Vector3(0, 4.75, 0), dr); Mats.box(Vector3(3.9, .22, .34), Mats.solid(Color(.07, .07, .08), .5, .6), Vector3(0, 1.7, -.06), dr).rotation.z = .05
func _multi(me: Mesh, mat: Material, xf: Array, far := 40.0) -> MultiMeshInstance3D:
	if xf.is_empty(): return null
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = me; mm.instance_count = xf.size(); for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var q := MultiMeshInstance3D.new(); q.multimesh = mm; q.material_override = mat; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.visibility_range_end = far; add_child(q); return q
## Parede entre duas colunas, vazada por um arco ogival.
static func _arcade() -> ArrayMesh:
	var s := _st(); var P := []; for i in 13: var t := i / 6.0 - 1; P.append(Vector2(signf(t) * 2.5 * pow(absf(t), .6), 4.6 + 2.9 * (1 - pow(absf(t), 1.8))))
	P.push_front(Vector2(-3, 4.6)); P.append(Vector2(3, 4.6))
	for i in P.size() - 1:
		var a: Vector2 = P[i]; var b: Vector2 = P[i + 1]; if b.x - a.x < .001: continue
		for f in [-1.0, 1.0]:
			for p in [[a.x, a.y], [b.x, b.y], [b.x, 11.0], [a.x, a.y], [b.x, 11.0], [a.x, 11.0]] if f < 0 else [[a.x, a.y], [b.x, 11.0], [b.x, b.y], [a.x, a.y], [a.x, 11.0], [b.x, 11.0]]: s.set_normal(Vector3(f, 0, 0)); s.add_vertex(Vector3(.38 * f, p[1], p[0]))
		var e := b - a; Graveyard._quad(s, Vector3(-.38, a.y, a.x), Vector3(0, e.y, e.x), Vector3(.76, 0, 0), Vector3(0, -e.x, e.y).normalized())
	return s.commit()
## Feixe de colunetas, com base e capitel.
static func _column() -> ArrayMesh:
	var s := _st(); var add := func(r0: float, r1: float, h: float, p: Vector3): var c := CylinderMesh.new(); c.bottom_radius = r0; c.top_radius = r1; c.height = h; c.radial_segments = 10; c.rings = 1; s.append_from(c, 0, Transform3D(Basis.IDENTITY, p + Vector3.UP * h / 2))
	add.call(.72, .62, .45, Vector3.ZERO); add.call(.42, .42, 4.3, Vector3.ZERO); add.call(.44, .66, .5, Vector3(0, 4.25, 0)); for i in 4: var a := TAU * (i + .5) / 4; add.call(.14, .14, 4.3, Vector3(cos(a) * .42, 0, sin(a) * .42))
	return s.commit()
static func _ribs(w: float, h: float) -> ArrayMesh:
	var s := _st(); for i in 16:
		var a := _vault(i / 8.0 - 1, w, h); var b := _vault((i + 1) / 8.0 - 1, w, h); var e := b - a; var nn := Vector3(e.y, -e.x, 0).normalized() * .28; var o := Vector3(a.x, a.y, -.2)
		Graveyard._quad(s, o + nn, Vector3(e.x, e.y, 0), Vector3(0, 0, .4), nn.normalized()); for f in [-1.0, 1.0]: Graveyard._quad(s, Vector3(a.x, a.y, .2 * f), Vector3(e.x, e.y, 0), nn, Vector3(0, 0, f))
	return s.commit()

func _windows() -> void:
	var fr := _st(); var xf := []; var P := [Vector2(-1.35, -.1), Vector2(-1.35, 3.5)]; for i in range(1, 10): var t := i / 5.0 - 1; P.append(Vector2(signf(t) * 1.35 * pow(absf(t), .6), 3.5 + 1.95 * (1 - pow(absf(t), 1.7))))
	P.append(Vector2(1.35, 3.5)); P.append(Vector2(1.35, -.1)); P.append(Vector2(-1.35, -.1))
	for i in P.size() - 1:
		var a: Vector2 = P[i]; var b: Vector2 = P[i + 1]; var e := b - a; if e.length() < .01: continue
		var o := Vector2(-e.y, e.x).normalized() * .2; Graveyard._quad(fr, Vector3(a.x, a.y, .16), Vector3(e.x, e.y, 0), Vector3(o.x, o.y, 0), Vector3(0, 0, 1)); Graveyard._quad(fr, Vector3(a.x, a.y, 0), Vector3(e.x, e.y, 0), Vector3(0, 0, .16), Vector3(-o.x, -o.y, 0).normalized())
	for z in [39.0, 33.0, 27.0, 21.0, 15.0, 5.0, -3.0]: for s in [-1, 1]:
		var b := Basis(Vector3.UP, -PI / 2 * s); var at := Vector3((W - .02) * s, 2.2, z); xf.append(Transform3D(b, at)); var mt := Mats.shader("glass", { glow = .55, seed = float(panes.size()) }); var q := Mats.mesh(Mats.quad(), mt, at + Vector3(-.04 * s, 2.72, 0), self); q.rotation.y = -PI / 2 * s; q.scale = Vector3(1.3, 2.72, 1); q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		panes.append({ pos = at + Vector3(0, 2.4, 0), n = Vector3(-s, 0, 0), mat = mt, used = false })
		var pm := Mats.shader("glass", { glow = .10, seed = float(panes.size() - 1), pool = true }); var l := Mats.mesh(Mats.plane(), pm, Vector3((W - 3.3) * s, .035, z), self); l.rotation.y = PI / 2 * s; l.scale = Vector3(1.5, 1, 2.9); l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pools.append(pm)
	_multi(fr.commit(), stone(), xf, 0)
	var rm := Mats.shader("glass", { glow = .8, seed = 31.0, rose = true }); var r := Mats.mesh(Mats.quad(), rm, Vector3(0, 9.0, N + .06), self); r.scale = Vector3(2.9, 2.9, 1); panes.append({ pos = Vector3(0, 9, N), n = Vector3(0, 0, 1), mat = rm, used = true }); var tr := TorusMesh.new(); tr.inner_radius = 2.85; tr.outer_radius = 3.3; tr.rings = 32; tr.ring_segments = 6; Mats.mesh(tr, stone(), Vector3(0, 9, N + .05), self).rotation.x = PI / 2

static func stone() -> Material: return Mats.solid(Color(.165, .165, .18), .92)
static func wood() -> Material: return Mats.room(1, Color.BLACK, Color.BLACK, Color(.105, .066, .046))
static func pew() -> Mesh:
	if _kit.has("pew"): return _kit.pew
	var s := _st(); for q in [[Vector3(3.9, .07, .46), Vector3(0, .46, -.04), 0.0], [Vector3(3.9, .62, .06), Vector3(0, .82, .22), .14], [Vector3(3.9, .05, .20), Vector3(0, .92, .36), 0.0], [Vector3(.09, .62, .56), Vector3(-1.96, .31, .02), 0.0], [Vector3(.09, .62, .56), Vector3(1.96, .31, .02), 0.0], [Vector3(.09, .58, .16), Vector3(-1.96, .88, .25), .14], [Vector3(.09, .58, .16), Vector3(1.96, .88, .25), .14], [Vector3(.08, .44, .4), Vector3(0, .22, .0), 0.0]]: var b := BoxMesh.new(); b.size = q[0]; s.append_from(b, 0, Transform3D(Basis(Vector3.RIGHT, q[2]), q[1]))
	_kit.pew = s.commit(); return _kit.pew
func _pews() -> void:
	var xf := []
	for z: float in _rows(): for s in [-1, 1]:
		var p := Vector3(3.7 * s, 0, z); var b := Mats.collider(Vector3(3.95, 1.0, .7), p + Vector3(0, .5, .05), self); pews.append({ pos = p, i = xf.size(), body = b, used = false }); xf.append(Transform3D(Basis(Vector3.UP, rng.randf_range(-.05, .05)), p))
		for x in 4: if rng.randf() < .62: seats.append(Vector3((2.15 + x * 1.0) * s + rng.randf_range(-.12, .12), 0, z - .02))
	var mm := _multi(pew(), wood(), xf, 44); for q in pews: q.mm = mm.multimesh

func _confess() -> void:
	var w := wood(); var dark := Mats.solid(Color(.004, .004, .006), 1.0); var vel := Mats.room(4, Color(.07, .010, .014), Color(.13, .018, .022))
	for p: Vector3 in BOXES:
		var b := Node3D.new(); b.position = p; b.rotation.y = -PI / 2 * signf(p.x); add_child(b) # +Z local aponta para a nave
		var ws := _st(); var ds := _st(); var vs := _st()
		for q in [[Vector3(2.9, .16, 1.5), Vector3(0, .08, 0)], [Vector3(2.9, 2.5, .08), Vector3(0, 1.3, -.7)], [Vector3(.10, 2.5, 1.4), Vector3(-1.4, 1.3, 0)], [Vector3(.10, 2.5, 1.4), Vector3(1.4, 1.3, 0)], [Vector3(.10, 2.5, 1.4), Vector3(-.48, 1.3, 0)], [Vector3(.10, 2.5, 1.4), Vector3(.48, 1.3, 0)], [Vector3(3.1, .24, 1.6), Vector3(0, 2.62, 0)], [Vector3(2.2, .22, 1.2), Vector3(0, 2.84, 0)], [Vector3(.10, .6, .10), Vector3(0, 3.2, .2)], [Vector3(.38, .10, .10), Vector3(0, 3.28, .2)]]: _cube(ws, q[0], q[1])
		_cube(ds, Vector3(2.7, 2.3, .04), Vector3(0, 1.3, -.1)); for s in [-1, 1]: _cube(vs, Vector3(.80, 1.7, .06), Vector3(.94 * s, 1.62, .62))
		for q in [[ws, w], [ds, dark], [vs, vel]]: _put(q[0], q[1], 46).reparent(b, false)
		var hg := Node3D.new(); hg.position = Vector3(-.43, 1.3, .66); b.add_child(hg); Mats.box(Vector3(.86, 2.3, .07), w, Vector3(.43, 0, 0), hg); Mats.box(Vector3(.46, .5, .09), dark, Vector3(.43, .45, 0), hg)
		Mats.collider(Vector3(1.7, 3, 3.0), p + Vector3(0, 1.5, 0), self); boxes.append({ node = b, door = hg, pos = p, n = Vector3(-signf(p.x), 0, 0), used = false })

func _chancel() -> void:
	var st := stone(); Mats.box(Vector3(4.2, 1.05, 1.5), st, Vector3(0, .52, -10.2), self); Mats.box(Vector3(4.6, .14, 1.8), st, Vector3(0, 1.1, -10.2), self); Mats.collider(Vector3(4.4, 2, 1.8), Vector3(0, 1, -10.2), self); var w := wood()
	Mats.box(Vector3(2.0, .04, 1.86), Mats.room(4, Color(.20, .19, .18), Color(.34, .32, .29)), Vector3(0, 1.18, -10.2), self)
	var x := Node3D.new(); x.position = Vector3(0, 4.2, N + .45); x.rotation.z = PI; add_child(x); Mats.box(Vector3(.30, 4.0, .22), w, Vector3.ZERO, x); Mats.box(Vector3(2.3, .30, .22), w, Vector3(0, .85, 0), x) # a cruz invertida
	for s in [-1, 1]: # tubos do órgão
		var xf := []; for i in 9: var h := 3.0 + 3.4 * (1 - absf(i - 4) / 4.6); xf.append(Transform3D(Basis.from_scale(Vector3(1, h, 1)), Vector3((6.1 + (i - 4) * .42) * s, 1.3 + h / 2, N + .7)))
		var c := CylinderMesh.new(); c.top_radius = .17; c.bottom_radius = .15; c.height = 1; c.radial_segments = 10; c.rings = 1; _multi(c, Mats.solid(Color(.20, .17, .12), .35, .7), xf, 50); Mats.box(Vector3(4.2, 1.3, 1.3), w, Vector3(6.1 * s, .65, N + .7), self); Mats.collider(Vector3(4.2, 3, 1.3), Vector3(6.1 * s, 1.5, N + .7), self)
	var g := Mats.mesh(Mats.plane(), Mats.shader("ring", { mode = 5, color = Color(.35, .5, .85), prog = 1.0, power = .22 }), Vector3(0, .03, 0), self); g.scale = Vector3(7.5, 1, 7.5); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Castiçais de ferro: a única luz quente da nave.
func _stands() -> void:
	var iron := Mats.solid(Color(.05, .05, .058), .5, .6); var wax := []; var cy := CylinderMesh.new(); cy.top_radius = .03; cy.bottom_radius = .035; cy.height = 1; cy.radial_segments = 7; cy.rings = 1; var sp := SphereMesh.new(); sp.radius = .018; sp.height = .09; sp.radial_segments = 6; sp.rings = 4
	for p: Vector3 in [Vector3(-2.0, 0, 41), Vector3(2.0, 0, 41), Vector3(-1.45, 0, 24.5), Vector3(1.45, 0, 24.5), Vector3(-1.9, 0, 11.6), Vector3(1.9, 0, 11.6), Vector3(-9.6, 0, 6.5), Vector3(9.6, 0, 6.5), Vector3(-9.6, 0, -7), Vector3(9.6, 0, -7), Vector3(-1.5, 1.17, -10.2), Vector3(1.5, 1.17, -10.2), Vector3(-9.8, 0, 40), Vector3(9.8, 0, 40.5), Vector3(9.8, 0, 20)]:
		var n := Node3D.new(); n.position = p; add_child(n); var h := 1.45 if p.y < .5 else .25; var s := _st(); var si := _st(); _cube(si, Vector3(.06, h, .06), Vector3(0, h / 2, 0)); _cube(si, Vector3(.38, .06, .38), Vector3(0, .03, 0)); _cube(si, Vector3(.9, .04, .06), Vector3(0, h, 0)); _put(si, iron, 46).reparent(n, false)
		for i in 5: var k := rng.randf_range(.14, .34); var o := Vector3((i - 2) * .2, h, 0); wax.append(Transform3D(Basis.from_scale(Vector3(1, k, 1)), p + o + Vector3.UP * k / 2)); s.append_from(sp, 0, Transform3D(Basis.IDENTITY, o + Vector3.UP * (k + .05)))
		var fl := Mats.mesh(s.commit(), Mats.glow(Color(1, .62, .25), 2.6), Vector3.ZERO, n); fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var l := Mats.omni(GOLD, 2.8, 9.5, Vector3(0, h + .7, .2), n); l.distance_fade_enabled = true; l.distance_fade_begin = 24; l.distance_fade_length = 6; lamps.append({ pos = p + Vector3.UP * (h + .2), light = l, flame = fl, on = true, k = 1.0, boss = p.z < GATE })
	_multi(cy, Mats.solid(Color(.58, .52, .40), .6), wax, 34)

static func bell() -> Mesh:
	if not _kit.has("bell"): _kit.bell = Mats.lathe(PackedVector2Array([Vector2(1.0, 0), Vector2(.93, .07), Vector2(.80, .26), Vector2(.66, .62), Vector2(.60, 1.0), Vector2(.54, 1.22), Vector2(.36, 1.36), Vector2(.10, 1.41), Vector2(.09, 1.6), Vector2(0, 1.62)]), 28, 0.0)
	return _kit.bell
static func bronze() -> StandardMaterial3D:
	if not _kit.has("bronze"): var b := StandardMaterial3D.new(); b.albedo_color = Color(.34, .245, .13); b.metallic = .55; b.roughness = .42; b.cull_mode = BaseMaterial3D.CULL_DISABLED; b.rim_enabled = true; b.rim = .5; _kit.bronze = b
	return _kit.bronze
static func cord() -> Material: return Mats.solid(Color(.30, .235, .15), .95)
func _bells() -> void:
	for p: Vector3 in BELLS:
		var n := Node3D.new(); n.position = p; add_child(n); var hg := Node3D.new(); hg.position = Vector3(0, 7.6, 0); n.add_child(hg); Mats.box(Vector3(1.9, .22, .22), wood(), Vector3.ZERO, hg); var b := Mats.mesh(bell(), bronze(), Vector3(0, -1.72, 0), hg); b.scale = Vector3.ONE * .95; Mats.sphere(.13, bronze(), Vector3(0, -1.72, 0), hg)
		var r := Node3D.new(); r.position = Vector3(.75, 7.6, 0); n.add_child(r); Mats.cyl(.028, .028, 6.3, cord(), Vector3(0, -3.15, 0), r); Mats.cyl(.055, .045, .5, Mats.room(4, Color(.20, .03, .03), Color(.3, .05, .05)), Vector3(0, -6.3, 0), r)
		var g := Mats.mesh(Mats.plane(), Mats.shader("ring", { mode = 5, color = PALE, prog = 1.0, power = .4 }), Vector3(0, .05, 0), n); g.scale = Vector3(1.6, 1, 1.6); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var l := Mats.omni(PALE, 1.6, 8, Vector3(0, 3.4, 0), n); var i := bells.size()
		bells.append({ node = n, hang = hg, rope = r, ring = g, light = l, rung = false, won = false }); m.add_inter(global_position + p + Vector3(.75, 0, 0), 2.2, "TOCAR SINO", _toll.bind(i), 1.1, n)

## Laço que despenca do teto, estala e sobe de volta.
static func noose(par: Node, at: Vector3, c: Color) -> void:
	var n := Node3D.new(); par.add_child(n); n.global_position = at + Vector3.UP * 9; n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; Mats.cyl(.04, .04, 14, cord(), Vector3(0, 8.1, 0), n); var t := TorusMesh.new(); t.inner_radius = .30; t.outer_radius = .38; t.rings = 18; t.ring_segments = 6; Mats.mesh(t, cord(), Vector3(0, .72, 0), n).rotation.x = PI / 2 - .25; var w := n.create_tween(); w.tween_property(n, "position:y", at.y, .09); w.tween_callback(func(): Sfx.at("slash", at, .9, .8); Sfx.at("slam", at, .7, 1.5); Fx.ring(at, c, 1.9, .35, 1.3); Soulfx.crack(par, at, c, 1.7, 1.2)); w.tween_interval(.5); w.tween_property(n, "position:y", at.y + 12, .6).set_ease(Tween.EASE_IN); w.tween_callback(n.queue_free)

## Cortina de cordas que fecha o altar.
func _ropes() -> void:
	ropes = Node3D.new(); ropes.position.z = GATE - .3; add_child(ropes); var c := CylinderMesh.new(); c.top_radius = .035; c.bottom_radius = .035; c.height = 1; c.radial_segments = 6; c.rings = 1; var xf := []; var t := TorusMesh.new(); t.inner_radius = .15; t.outer_radius = .21; t.rings = 14; t.ring_segments = 6; var xt := []
	for i in 44: var x := -W + .35 + i * .496; var y := rng.randf_range(.1, 2.6); var h := 14.0 - y; xf.append(Transform3D(Basis.from_scale(Vector3(1, h, 1)), Vector3(x + rng.randf_range(-.1, .1), y + h / 2, rng.randf_range(-.35, .35)))); if i % 2: xt.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI / 2), xf[-1].origin * Vector3(1, 0, 1) + Vector3.UP * (y - .2)))
	for q in [[c, xf], [t, xt]]: _multi(q[0], cord(), q[1], 60).reparent(ropes, false)
	gate = Mats.collider(Vector3(W * 2, 5, .6), Vector3(0, 2.5, GATE - .3), self)

# ---- a congregação: só existe na luz do relâmpago
func _people() -> void:
	crowd = Node3D.new(); crowd.visible = false; add_child(crowd); var robe := Mats.lathe(PackedVector2Array([Vector2(.36, 0), Vector2(.33, .40), Vector2(.30, .80), Vector2(.33, 1.06), Vector2(.27, 1.22), Vector2(.16, 1.31), Vector2(.185, 1.44), Vector2(.175, 1.60), Vector2(.09, 1.72), Vector2(0, 1.75)]), 12, .12)
	var mt := Mats.solid(Color(.030, .033, .044), .95).duplicate() as StandardMaterial3D; mt.emission_enabled = true; mt.emission = Color(.006, .008, .014); mt.rim_enabled = true; mt.rim = .9; var b := _multi(robe, mt, seats.map(func(p): return Transform3D(Basis(Vector3.UP, rng.randf_range(-.2, .2)).scaled(Vector3.ONE * rng.randf_range(.94, 1.08)), p)), 44); b.reparent(crowd, false)
	var fm := StandardMaterial3D.new(); fm.vertex_color_use_as_albedo = true; fm.albedo_color = Color(1.05, 1.12, 1.25); fm.roughness = .7; fm.emission_enabled = true; fm.emission = Color(.05, .07, .10); heads = _multi(_visage(), fm, seats.map(func(p): return Transform3D(Basis.IDENTITY, p)), 44); heads.reparent(crowd, false)
## Rosto comprido, de olhos fundos e boca aberta demais.
static func _visage() -> ArrayMesh:
	if _kit.has("face"): return _kit.face
	var s := _st(); var sk := Color(.30, .31, .33); var k := Color(.006, .006, .010)
	for q in [[Vector3(0, .02, 0), Vector3(.088, .135, .095), sk], [Vector3(0, -.10, .012), Vector3(.060, .085, .072), sk * .82], [Vector3(.036, .035, .078), Vector3(.019, .024, .022), k], [Vector3(-.036, .035, .078), Vector3(.019, .024, .022), k], [Vector3(0, -.005, .094), Vector3(.011, .034, .014), sk * 1.1], [Vector3(0, -.105, .070), Vector3(.020, .038, .020), k]]:
		for j in 7: for i in 10: for v in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			var t: float = PI * (j + v[1]) / 7.0; var a: float = TAU * (i + v[0]) / 10.0; var p := Vector3(sin(t) * cos(a), cos(t), sin(t) * sin(a)); s.set_color(q[2]); s.set_normal((p / (q[1] as Vector3)).normalized()); s.add_vertex(q[0] + p * q[1])
	_kit.face = s.commit(); return _kit.face
## `mode`: 0 de costas para você, 1 todos olham, 2 de pé e olhando.
func _seat(mode: int) -> void:
	var p := here(); crowd.scale.y = 1.26 if mode == 2 else 1.0
	for i in seats.size(): var s: Vector3 = seats[i]; var d := p - s; var y := PI if mode == 0 else atan2(d.x, d.z); heads.multimesh.set_instance_transform(i, Transform3D((Basis(Vector3.UP, y) * Basis(Vector3.BACK, sin(i * 7.3) * .3)).scaled(Vector3.ONE * (1.02 if mode > 0 else .6)), s + Vector3(sin(y) * .115, 1.49, cos(y) * .115)))
## Um clarão único que morre devagar: nada de pisca-pisca.
func flash(k := 1.0) -> void:
	bolt = k; m.later(randf_range(.15, .7), func(): Sfx.play("thunder", .9 * k, randf_range(.85, 1.1)))
	if busy or woke or m.fighting or Game.opt.scares == 0: return
	var p := here(); if p.z < 11: return
	act += 1
	match act:
		1: _seat(0); crowd.visible = true
		2: _seat(1); crowd.visible = true; m.later(.25, func(): Sfx.play("whisper", 1.1, .7))
		3: _seat(2); crowd.visible = true; Sfx.play("sting", .9, .9); m.hud_glitch(.25)
		4: m.later(.3, func(): Sfx.play("breath", .9, .8)) # vazio
		_: act = randi_range(0, 2)

# ---- travessia
func tick(dt: float) -> void:
	if m.player.dead: return
	var p := here(); storm -= dt; if storm <= 0: storm = randf_range(7, 13) if not woke else randf_range(5, 8); flash()
	bolt = move_toward(bolt, 0, dt * 1.35); var b := bolt * bolt; sun.light_energy = 5.0 * b; m.we.environment.ambient_light_energy = 1.9 + 3.6 * b; sun.visible = b > .003; if bolt <= .12: crowd.visible = false
	for q in panes: q.mat.set_shader_parameter("glow", .0 if q.get("gone", false) else .5 + .05 * sin(m.time * .7 + q.pos.z) + 2.6 * b)
	for q in pools: q.set_shader_parameter("glow", .10 + .75 * b)
	for i in lamps.size(): var l: Dictionary = lamps[i]; l.k = move_toward(l.k, 1.0 if l.on else 0.0, dt * 2.5); l.light.visible = l.k > .01; l.flame.visible = l.on; l.light.light_energy = 3.2 * l.k * (1 + .13 * sin(m.time * 11 + i * 2) + .09 * sin(m.time * 23 + i))
	for q in bells: if q.get("sw", 0.0) > .01: q.sw *= exp(-dt * .45); q.hang.rotation.z = sin(m.time * 3.1) * q.sw; q.rope.position.y = 7.6 + .5 * sin(m.time * 3.1 + 1) * q.sw
	odd -= dt; if odd <= 0: odd = randf_range(6, 12); _noise(p)
	if busy or woke: _herd(dt)
	if busy: if alive <= 0: busy = false; m.fighting = false; Sfx.music("loop_church", .0); Sfx.play("reward", .5, .8); var cb := done; done = Callable(); if cb.is_valid(): cb.call()
	if busy: m._goal()
	elif opened and not woke and p.z < 6.0: _wake()
## Sons sem dono: passos no coro, banco que range, nota solta do órgão.
func _noise(p: Vector3) -> void:
	var at := global_position + p + Vector3(randf_range(-8, 8), 1, randf_range(-9, 9)); Sfx.at(["creak", "whisper", "knock", "cry", "step"].pick_random(), at, .9, randf_range(.7, 1.0))
	if not busy and not woke and randf() < .4: var l: Array = pews.filter(func(q): return not q.used and absf(q.pos.z - p.z) < 7 and absf(q.pos.z - p.z) > 1.5); if l: _nudge(l.pick_random())
func _nudge(q: Dictionary) -> void: # um banco se arrasta sozinho
	Sfx.at("creak", global_position + q.pos, 1.3, .6); var x: Transform3D = q.mm.get_instance_transform(q.i); var w := create_tween(); w.tween_method(func(v: float): if not q.used: q.mm.set_instance_transform(q.i, Transform3D(x.basis.rotated(Vector3.UP, .05 * v), x.origin + Vector3(0, 0, -.22 * v))), 0.0, 1.0, .7)

## Quem perde o caçador de vista atravessa colunas e confessionários até ele.
func _herd(dt: float) -> void:
	var pp := m.player.global_position
	for f: Foe in get_tree().get_nodes_in_group("foes"): 
		if f.big: continue
		f.home = Vector3(pp.x, f.home.y, pp.z); f.bounds = 12; if f.spawn_t > 0: continue
		var d := f.to_player(); var L := d.length(); var t: float = f.get_meta("lost", 0.0); t = t + dt if L > 1.2 and not m.player.clear_line(pp + Vector3.UP * 1.3, f.global_position + Vector3.UP * 1.3) else 0.0; f.set_meta("lost", t)
		if L > 1.8 and t > .6: f.position += d / L * dt * (2.4 if f.weak else 3.6)
		elif L <= 1.8: _expel(f, dt)

## De perto ninguém fica dentro da pedra ou da madeira, onde o tiro não chega: sai pelo lado do caçador.
func _expel(f: Foe, dt: float) -> void:
	var o := f.global_position - global_position; var q := Vector2(o.x, o.z); var h := here()
	for r: Rect2 in solids:
		var g := r.grow(.15); if not g.has_point(q): continue
		var out := [Vector3(1, 0, 0), g.end.x - q.x] if h.x > g.end.x else [Vector3(-1, 0, 0), q.x - g.position.x] if h.x < g.position.x else [Vector3(0, 0, 1), g.end.y - q.y] if h.z > g.get_center().y else [Vector3(0, 0, -1), q.y - g.position.y]
		f.position += (out[0] as Vector3) * minf(float(out[1]) + .05, dt * 6.0); return

func rouse(pl: Array, cb: Callable) -> void:
	busy = true; done = cb; alive = pl.size(); m.fighting = true; m.wave = []; m.wave_alive = 1; m.wave_t = 9e9; m._goal(); Sfx.play("lock", .6, .6); Fx.kick(.25); Sfx.music("loop_church", .85); crowd.visible = false
	var t := .5; for k in pl: m.later(t, _burst.bind(k)); t += 1.4
## Sai do confessionário mais perto que esteja à vista; sem ele, atravessa o vitral.
func _burst(k: String) -> void:
	var p := here(); var fw := -m.player.cam.global_basis.z; fw.y = 0; fw = fw.normalized(); var b := {}; var bs := 1e9
	for q in boxes: if not q.used: var d: Vector3 = q.pos + q.n * 1.6 - p; d.y = 0; var L := d.length(); var s := L + (1 - fw.dot(d.normalized())) * 4; if L > 2 and L < 12 and s < bs: bs = s; b = q
	if b: _confession(b, k); return
	for q in panes: if not q.used: var d: Vector3 = q.pos - p; d.y = 0; var s := absf(d.length() - 6) + (1 - fw.dot(d.normalized())) * 5; if s < bs: bs = s; b = q
	if b: _crash(b, k)
	else: var a := randf() * TAU; var at := Vector3(clampf(p.x + cos(a) * 4, -9, 9), 0, clampf(p.z + sin(a) * 4, 11, 44)); Fx.sigil(global_position + at, PALE, 1.4, 1.5); _spawn(k, global_position + at)
func _confession(q: Dictionary, k: String) -> void:
	q.used = true; var at: Vector3 = global_position + q.pos + q.n * 1.0; var l := Mats.omni(PALE, 0, 7, Vector3(0, 1.5, .5), q.node); m.hud.warn_from(q.node); var dr: Node3D = q.door
	var w := create_tween(); for i in 3: w.tween_callback(func(): Sfx.at("knock", at, 1.5, .7); Fx.kick(.15)); w.tween_method(func(v: float): dr.rotation.y = -.12 * sin(PI * v) + randf_range(-.01, .01); l.light_energy = (i + v) * 1.5, 0.0, 1.0, .28)
	w.tween_callback(func(): Sfx.at("slam", at, 1.3, 1.1); Sfx.at("scream", at, .9, 1.1); Fx.kick(.5); Fx.flash(at + Vector3.UP * 1.4, PALE, 10, 10, .5); Fx.ring(at, PALE, 3, .5, 1.6); Soulfx.smoke(m, at + Vector3.UP, Color(.28, .30, .36), .8, 5, 1.1); Soulfx.motes(m, at + Vector3.UP * 1.3, Color(.16, .10, .06, 1), 34, Vector2(.11, .05), { direction = q.n, spread = 50.0, initial_velocity_min = 2.5, initial_velocity_max = 7.0, gravity = Vector3(0, -12, 0) }, 0); _spawn(k, at + q.n * .9))
	w.tween_property(dr, "rotation:y", -2.1, .28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK); w.tween_property(l, "light_energy", 1.0, 1.5); w.tween_interval(6); w.tween_property(l, "light_energy", 0.0, 2.0)
func _crash(q: Dictionary, k: String) -> void:
	q.used = true; flash(1.0); var at: Vector3 = global_position + q.pos; var l := Mats.omni(PALE, 5, 9, q.pos + q.n * .8, self); create_tween().tween_property(l, "light_energy", .6, .9); Sfx.at("charge", at, 1.1, .8); Fx.beam(at, at + q.n * .1, PALE, 2.2, .5)
	m.later(.75, func():
		q.gone = true; Sfx.at("crit", at, 1.6, 1.6); Sfx.at("crit", at, 1.4, .9); Sfx.at("burst", at, 1, 1.3); Fx.kick(.55); Fx.flash(at + q.n, PALE, 12, 12, .5)
		for c in [Color(.2, .35, 1, 1), Color(1, .15, .15, 1), Color(1, .7, .2, 1)]: Soulfx.motes(m, at + q.n * .2, c, 30, Vector2(.12, .16), { direction = q.n, spread = 55.0, initial_velocity_min = 2.0, initial_velocity_max = 9.0, gravity = Vector3(0, -11, 0), emission_sphere_radius = 1.2, lifetime = 1.3, angular_velocity_max = 500.0 })
		var g: Vector3 = Vector3(at.x, global_position.y, at.z) + q.n * 2.4; Fx.sigil(g, PALE, 1.4, 1.0); _spawn(k, g))
func _spawn(k: String, at: Vector3) -> void:
	if m.over or m.player.dead: return
	var f: Foe
	if k == "minion": f = Minion.new(); m.add_child(f); f.setup(m, m.player, at); f.gone.connect(m._foe_gone); f.spawn_t = 1.2
	else: f = m.spawn(k, at, at, 12)
	f.gone.connect(func(_f, _c): alive -= 1)

# ---- bancos pelo ar
## Ergue o banco livre mais próximo de `at` e o arremessa onde o caçador está.
func hurl(at: Vector3, d: float, hang := 1.0) -> bool:
	var b := {}; var bs := 1e9; for q in pews: if not q.used: var L: float = (global_position + q.pos).distance_to(at); if L < bs: bs = L; b = q
	if b.is_empty(): return false
	b.used = true; var x: Transform3D = b.mm.get_instance_transform(b.i); b.mm.set_instance_transform(b.i, Transform3D(Basis.from_scale(Vector3.ONE * .0001), x.origin)); b.body.queue_free(); var n := Mats.mesh(pew(), wood(), Vector3.ZERO, self); n.transform = x; n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; Sfx.at("creak", n.global_position, 1.3, .6); Sfx.at("levitate", n.global_position, .7, 1); Fx.ring(n.global_position, PALE, 2.4, .6, 1.2); m.hud.warn_from(n)
	var s := { a = Vector3.ZERO, b = Vector3.ZERO }; var up := x.origin + Vector3(0, 2.6, 0); var rr := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-.6, .6)); var w := n.create_tween()
	w.tween_method(func(v: float): n.position = x.origin.lerp(up, smoothstep(0, 1, v)) + Vector3(sin(v * 40), cos(v * 33), 0) * .03; n.rotation = rr * .35 * v, 0.0, 1.0, hang * .6)
	w.tween_callback(func(): s.a = n.position; s.b = here() + m.player.velocity * .25; s.b.y = .3; Fx.warn(global_position + s.b * Vector3(1, 0, 1), 1.7, hang * .4 + .42); Sfx.at("charge", n.global_position, .8, 1.2)); w.tween_interval(hang * .4)
	w.tween_method(func(v: float): n.position = s.a.lerp(s.b, v) + Vector3.UP * .8 * sin(PI * v); n.rotation = rr * (.35 + 4.0 * v), 0.0, 1.0, .42).set_ease(Tween.EASE_IN)
	w.tween_callback(func(): var g := Vector3(n.global_position.x, global_position.y, n.global_position.z); Sfx.at("slam", g, 1.3, .9); Sfx.at("door_slam", g, .8, 1.2); Fx.kick(.5); Fx.ring(g, GOLD, 2.6, .4, 1.3); Soulfx.smoke(m, g + Vector3.UP * .3, Color(.30, .28, .26), .8, 4, .9); Soulfx.motes(m, g + Vector3.UP * .5, Color(.17, .10, .06, 1), 44, Vector2(.20, .05), { initial_velocity_min = 2.5, initial_velocity_max = 8.0, gravity = Vector3(0, -12, 0), spread = 85.0, angular_velocity_max = 600.0, lifetime = 1.2 }, 0); if m.player.global_position.distance_to(g) < 1.7: m.player.hurt(d * Game.threat_dmg(), (m.player.global_position - g).normalized()))
	w.tween_callback(n.queue_free); return true

# ---- sinos
func _toll(i: int) -> void:
	var b: Dictionary = bells[i]; b.rung = true; b.sw = .85; var at: Vector3 = global_position + b.node.position; Sfx.play("bell", 1.1, .9, 0); m.later(1.9, func(): Sfx.play("bell", .8, .9, 0)); Fx.kick(.5); flash(1.0); for k in 3: m.later(.18 * k, func(): Fx.ring(at, GOLD, 5 + k * 2.5, .9, 1.5); Soulfx.shell(m, at + Vector3.UP * 6.4, GOLD, 2.4 + k, .8))
	b.ring.material_override.set_shader_parameter("color", GOLD); b.light.light_color = GOLD; b.light.light_energy = 3.0; m.hud.toast("O sino chamou a congregação. Cuidado com os bancos!", GOLD, 3.5)
	var r: Array = m.roster; var pl: Array = [[r[1], "minion"], [r[2], r[0]], [r[3], "minion", r[1]]][lit].duplicate(); if Game.threat >= 4: pl.append("minion")
	rouse(pl, func(): b.won = true; lit += 1; _won()); for k in 1 + lit: m.later(3.0 + 4.0 * k, func(): if busy: hurl(m.player.global_position, 15, 1.3))
func _won() -> void:
	m.gain(int(55 * Game.threat_loot()), 5, m.player.global_position + Vector3.UP * 2); m.player.heal(18); m._goal()
	if lit < 3: m.hud.toast("Sino %d de 3. As cordas do altar estremecem." % lit, GOLD, 3.5); Sfx.play("creak", 1, .5); return
	opened = true; m.hud.toast("As cordas subiram. Vá até o altar.", GOLD, 5); Sfx.play("creak", 1.2, .5); Fx.kick(.5); gate.queue_free(); ropes.create_tween().tween_property(ropes, "position:y", 14.0, 2.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
func dark() -> void: for l in lamps: if l.boss: l.on = false; Soulfx.smoke(m, global_position + l.pos, Color(.22, .24, .28), .25, 2, 1.3)
func relight() -> void: for l in lamps: l.on = true

## As cordas caem de novo e o Sineiro desce do alto, pendurado.
func _wake() -> void:
	woke = true; crowd.visible = false; m.player.area = Rect2(-W + .6, -8.8, W * 2 - 1.2, GATE + 7.9); ropes.create_tween().tween_property(ropes, "position:y", 0.0, .5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC); Sfx.play("slam", 1, .7); Fx.kick(.5); var at := global_position + Vector3(0, 0, -4)
	for i in 3: m.later(.9 * i, func(): Sfx.play("bell", 1.1, .55, 0); Fx.kick(.35 + .15 * i); Fx.ring(at, PALE, 4 + i * 2, .9, 1.5); flash(.8))
	m.later(2.7, func(): m.wake_boss(at, Sineiro.new()))

class_name Catacomb extends Node3D
## A Cripta: túneis alagados sob o cemitério. Três altares abrem a câmara da Mãe.
## Coordenadas locais: a câmara fica na origem; o caçador desce pelo sul e sobe o mapa.

const MAP := [
	"....BBBBBBB....",
	"....BBBBBBB....",
	"....BBBBBBB....",
	"....BBBBBBB....",
	"....BBBBBBB....",
	"....BBBBBBB....",
	".......D.......",
	"aaa...HHH...bbb",
	"aaa###HHH###bbb",
	"aaa...HHH...bbb",
	".#.....#.....#.",
	".#############.",
	".#..#.....#..#.",
	".#..#.ccc.#..#.",
	".#..##ccc##..#.",
	".#....ccc....#.",
	".#.....#.....#.",
	".#############.",
	".......#.......",
	".......S.......",
]
const C := 3.6
const TOP := { "#": 2.9, "S": 2.9, "D": 2.9, "a": 3.9, "b": 3.9, "c": 3.9, "H": 4.8, "B": 7.6 }
const START := Vector3(0, 0, 16.3 * C)
const ALTARS := [Vector2i(7, 14), Vector2i(1, 8), Vector2i(13, 8)]
const TRAPS := [Vector2i(1, 13), Vector2i(1, 14), Vector2i(13, 13), Vector2i(13, 14), Vector2i(4, 11), Vector2i(10, 11), Vector2i(4, 17), Vector2i(10, 17), Vector2i(7, 10)] # mãos nas paredes
const LAMPS := [Vector2i(7, 18), Vector2i(5, 17), Vector2i(9, 17), Vector2i(2, 17), Vector2i(12, 17), Vector2i(7, 16), Vector2i(1, 15), Vector2i(13, 15), Vector2i(1, 12), Vector2i(13, 12), Vector2i(5, 14), Vector2i(9, 14), Vector2i(4, 12), Vector2i(10, 12), Vector2i(7, 11), Vector2i(3, 11), Vector2i(11, 11), Vector2i(4, 8), Vector2i(10, 8)]
const AMBUSH := [3, 8, 14, 20, 26, 32]  # túneis novos pisados até cada emboscada
const FIRE := Color(1.0, .55, .20)
const COLD := Color(.35, .95, .85)
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

var m: Mission
var rng := RandomNumberGenerator.new()
var lamps: Array = []      # {pos, light, flame, on, near}
var coffins: Array = []    # {pos, n, mm, i, used}
var traps: Array = []
var altars: Array = []
var lit := 0               # altares vencidos
var seen := {}             # células pisadas
var steps := 0
var ambush := 0
var alive := 0
var busy := false
var done := Callable()
var woke := false
var opened := false
var slab: Node3D
var gate: StaticBody3D
var water: ShaderMaterial
var drip := 4.0
var was := Vector3.ZERO
var stir := 0.0
var pend: Array = []       # quem ainda vai surgir nesta leva
var pend_t := 0.0
var vigil: Array = []      # vultos que só observam
var vigil_t := 7.0
# a perseguidora
var shade: SpectreModel
var shade_t := 16.0
var shade_lit := 0.0
var shade_beat := 0.0
static var _kit := {}

static func build(mission: Mission, at: Vector3) -> Catacomb:
	var g := Catacomb.new(); g.m = mission; g.position = at; mission.add_child(g); g._make(); return g

static func ch(c: Vector2i) -> String: return MAP[c.y][c.x] if c.y >= 0 and c.y < MAP.size() and c.x >= 0 and c.x < 15 else "."
static func mid(c: Vector2i) -> Vector3: return Vector3((c.x - 7) * C, 0, (c.y - 2.5) * C)
static func cell(p: Vector3) -> Vector2i: return Vector2i(roundi(p.x / C) + 7, roundi(p.z / C + 2.5))
func walk(c: Vector2i) -> bool: var k := ch(c); return k != "." and (k != "D" or opened)
func here() -> Vector3: return m.player.global_position - global_position

## Próximo ponto do caminho entre dois lugares do mundo.
func path(a: Vector3, b: Vector3) -> Vector3:
	var s := cell(a - global_position); var e := cell(b - global_position); if s == e or ch(s) == ch(e) and ch(s) != "#": return b
	var from := { e: e }; var q := [e]
	while q:
		var c: Vector2i = q.pop_front(); if c == s: break
		for d in DIRS: if walk(c + d) and not from.has(c + d): from[c + d] = c; q.append(c + d)
	return global_position + mid(from[s]) if from.has(s) else b

# ---- cenário
func _make() -> void:
	rng.seed = 9; _walls(); _solid(); _candles(); _altars(); _chamber()
	for c in TRAPS: _trap(c)
	water = Mats.shader("water"); var w := Mats.mesh(Mats.plane(), water, Vector3(0, -.035, 8.0 * C), self); w.scale = Vector3(7.5 * C, 1, 9.5 * C); w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for z in [3, 8, 13]: var n := Mats.mesh(Mats.plane(), Mats.shader("mist", { color = Color(.16, .30, .30), amount = .26 }), Vector3(0, .30, z * C), self); n.scale = Vector3(7.5 * C, 1, 5 * C * .5); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _walls() -> void:
	var mats := [Mats.room(4, Color(.075, .080, .082), Color(.145, .145, .14)), Mats.room(3, Color(.105, .108, .11), Color(.20, .195, .185)), Mats.room(4, Color(.050, .046, .044), Color(.10, .09, .08)), Mats.room(4, Color(.05, .052, .056), Color(.09, .09, .092))] # piso, parede, nicho, teto
	var ribs := []; var cof := []; var body := []; var skulls := []
	for by in range(0, 20, 5):
		for bx in range(0, 15, 5):
			var sf := []; var used := [false, false, false, false]; for i in 4: var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); sf.append(s)
			cof.clear(); skulls.clear(); body.clear(); var spots := []
			for y in range(by, by + 5): for x in range(bx, bx + 5):
				var c := Vector2i(x, y); var k := ch(c); if k == ".": continue
				var o := mid(c); var h: float = TOP[k]; var fy: float = -.14 if k in ["#", "S"] else 0.0; var z := C / 2; used[0] = true; used[3] = true
				Graveyard._quad(sf[0], o + Vector3(-z, fy, -z), Vector3(C, 0, 0), Vector3(0, 0, C), Vector3.UP); Graveyard._quad(sf[3], o + Vector3(-z, h, -z), Vector3(C, 0, 0), Vector3(0, 0, C), Vector3.DOWN)
				for d: Vector2i in DIRS:
					var n := Vector3(-d.x, 0, -d.y); var u := Vector3(d.y, 0, -d.x) * -1.0; var e := o - n * z; var kk := ch(c + d)
					if kk != ".":
						var h2: float = TOP[kk]; if h > h2: used[1] = true; Graveyard._quad(sf[1], e - u * z + Vector3.UP * h2, u * C, Vector3.UP * (h - h2), n)
						var f2: float = -.14 if kk in ["#", "S"] else 0.0; if f2 > fy: used[1] = true; Graveyard._quad(sf[1], e - u * z + Vector3.UP * fy, u * C, Vector3.UP * (f2 - fy), n)
						if k in ["#", "S"] and (d.x + d.y > 0 or not kk in ["#", "S"]): ribs.append(Transform3D(Basis(Vector3.UP, atan2(n.x, n.z)), e))
						continue
					used[1] = true
					if k == "B" or k == "H" or k == "D" or k == "S" or c in TRAPS or rng.randf() < .25: Graveyard._quad(sf[1], e - u * z + Vector3.UP * fy, u * C, Vector3.UP * (h - fy), n); continue
					# nichos de sepultamento, dois por parede
					used[2] = true; var lo := fy; var w := 1.05; var dp := .72
					for y0 in [.45, 1.55]:
						var y1: float = y0 + .78; Graveyard._quad(sf[1], e - u * z + Vector3.UP * lo, u * C, Vector3.UP * (y0 - lo), n)
						for s in [-1, 1]: Graveyard._quad(sf[1], e + u * (w if s > 0 else -z) + Vector3.UP * y0, u * (z - w), Vector3.UP * (y1 - y0), n)
						var a: Vector3 = e - u * w + Vector3.UP * y0; var b: Vector3 = -n * dp; var hv: Vector3 = Vector3.UP * (y1 - y0)
						Graveyard._quad(sf[2], a + b, u * w * 2, hv, n); Graveyard._quad(sf[2], a, u * w * 2, b, Vector3.UP); Graveyard._quad(sf[2], a + hv, u * w * 2, b, Vector3.DOWN); Graveyard._quad(sf[2], a, b, hv, u); Graveyard._quad(sf[2], a + u * w * 2, b, hv, -u); lo = y1
						var p: Vector3 = e + Vector3.UP * (y0 + .01) - n * dp * .5; var yaw := atan2(-u.z, u.x); var r := rng.randf()
						if r < .48: cof.append(Transform3D(Basis(Vector3.UP, yaw + rng.randf_range(-.05, .05)).scaled_local(Vector3(.98, .92, .68)), p)); spots.append({ pos = p, n = n, used = false })
						elif r < .72: body.append(Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(.9, .30, .26)), p)); skulls.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * .95), p + u * .80 + Vector3.UP * .10))
						else: for i in 7: skulls.append(Transform3D(Basis(Vector3.UP, atan2(n.x, n.z) + rng.randf_range(-.6, .6)).scaled(Vector3.ONE * rng.randf_range(.85, 1.1)), p + u * (i - 3) * .27 + n * rng.randf_range(-.05, .22) + Vector3.UP * .10))
					Graveyard._quad(sf[1], e - u * z + Vector3.UP * lo, u * C, Vector3.UP * (h - lo), n)
			for i in 4: if used[i]: var q := Mats.mesh(sf[i].commit(), mats[i], Vector3.ZERO, self); q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.visibility_range_end = 46
			var mc := _multi(Graveyard._coffin(true), _wood(), cof); for i in spots.size(): spots[i].mm = mc.multimesh; spots[i].i = i; coffins.append(spots[i])
			_multi(_skull(), _bone(), skulls); _multi(Graveyard._mound(), Mats.room(4, Color(.20, .18, .15), Color(.33, .30, .25)), body)
	_multi(_rib(), mats[1], ribs, 99)

func _multi(me: Mesh, mat: Material, xf: Array, far := 26.0) -> MultiMeshInstance3D:
	if xf.is_empty(): return null
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = me; mm.instance_count = xf.size(); for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = mat; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.visibility_range_end = far; add_child(n); return n
static func _wood() -> Material: return Mats.room(1, Color.BLACK, Color.BLACK, Color(.085, .055, .040))
static func _bone() -> Material:
	if not _kit.has("bone"): var b := StandardMaterial3D.new(); b.vertex_color_use_as_albedo = true; b.roughness = .8; _kit.bone = b
	return _kit.bone
static func _skull() -> ArrayMesh:
	if _kit.has("skull"): return _kit.skull
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); var bone := Color(.36, .32, .25)
	for q in [[Vector3(0, .03, 0), Vector3(.105, .11, .13), bone], [Vector3(0, -.045, .055), Vector3(.07, .055, .075), bone * .9], [Vector3(.042, .018, .100), Vector3(.030, .030, .034), Color(.015, .01, .01)], [Vector3(-.042, .018, .100), Vector3(.030, .030, .034), Color(.015, .01, .01)], [Vector3(0, -.022, .122), Vector3(.013, .018, .014), Color(.015, .01, .01)], [Vector3(0, -.066, .124), Vector3(.045, .006, .012), Color(.03, .02, .02)]]:
		for j in 6: for i in 9: for v in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			var t: float = PI * (j + v[1]) / 6.0; var a: float = TAU * (i + v[0]) / 9.0; var p := Vector3(sin(t) * cos(a), cos(t), sin(t) * sin(a)); s.set_color(q[2]); s.set_normal((p / (q[1] as Vector3)).normalized()); s.add_vertex(q[0] + p * q[1])
	_kit.skull = s.commit(); return _kit.skull
## Arco de pedra que fecha o túnel em abóbada.
static func _rib() -> ArrayMesh:
	if _kit.has("rib"): return _kit.rib
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); var z := C / 2; var t := .22; var pts := [Vector2(-1.48, -.14), Vector2(-1.48, 1.55)]
	for i in range(1, 12): var a := PI * (1 - i / 12.0); pts.append(Vector2(cos(a) * 1.48, 1.55 + pow(sin(a), .8) * 1.12))
	pts.append(Vector2(1.48, 1.55)); pts.append(Vector2(1.48, -.14))
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]; var b: Vector2 = pts[i + 1]; var A := Vector2(-z if i < 1 else z if i > pts.size() - 3 else a.x * z / 1.48, a.y if i < 1 or i > pts.size() - 3 else 2.92); var B := Vector2(-z if i < 1 else z if i > pts.size() - 3 else b.x * z / 1.48, b.y if i < 1 or i > pts.size() - 3 else 2.92)
		for f in [-1.0, 1.0]:
			var v := [Vector3(a.x, a.y, t * f), Vector3(b.x, b.y, t * f), Vector3(B.x, B.y, t * f), Vector3(A.x, A.y, t * f)]
			for k in ([0, 1, 2, 0, 2, 3] if (v[1] - v[0]).cross(v[2] - v[0]).z * f < 0 else [0, 2, 1, 0, 3, 2]): s.set_normal(Vector3(0, 0, f)); s.add_vertex(v[k])
		var e := b - a; var nn := Vector3(e.y, -e.x, 0).normalized(); Graveyard._quad(s, Vector3(a.x, a.y, -t), Vector3(e.x, e.y, 0), Vector3(0, 0, t * 2), nn)
	_kit.rib = s.commit(); return _kit.rib

func _solid() -> void:
	Mats.collider(Vector3(90, 1, 110), Vector3(0, -.5, 24), self)
	for y in range(-1, 21): # paredes em faixas
		var x := -1
		while x < 16:
			var c := Vector2i(x, y); var e := c
			while ch(e) == "." and e.x < 16: e.x += 1
			if e.x > c.x: Mats.collider(Vector3((e.x - c.x) * C, 8, C), mid(c) + Vector3((e.x - c.x - 1) * C / 2, 4, 0), self); x = e.x
			else: x += 1
	slab = Node3D.new(); slab.position = mid(Vector2i(7, 6)); add_child(slab); var st := Mats.room(4, Color(.13, .13, .135), Color(.24, .235, .22)); Mats.box(Vector3(C, 2.95, .5), st, Vector3(0, 1.45, 0), slab)
	for i in 3: var a := TAU * i / 3 + PI / 2; var g := Mats.mesh(Mats.quad(), Mats.shader("ring", { mode = 5, color = FIRE, prog = 1.0, power = .06 }), Vector3(cos(a) * .55, 1.55 + sin(a) * .5, .27), slab); g.scale = Vector3(.42, .42, 1); g.name = "sel%d" % i
	gate = Mats.collider(Vector3(C, 4, .6), slab.position + Vector3(0, 2, 0), self)

## Velas amontoadas ao pé da parede: cera, chama e luz que apagam juntas.
func _candles() -> void:
	var wax := []
	for c: Vector2i in LAMPS:
		var sd := Vector3(.35, 0, .35); for d: Vector2i in DIRS: if ch(c + d) == ".": sd = Vector3(d.x, 0, d.y); break
		_candle(mid(c) + sd * 1.50, wax)
	for c: Vector2i in [Vector2i(6, 7), Vector2i(8, 7), Vector2i(6, 9), Vector2i(8, 9)]: _candle(mid(c) + Vector3((c.x - 7) * 1.4, 0, (c.y - 8) * 1.4), wax)
	for a in 6: var t := TAU * (a + .5) / 6; _candle(Vector3(cos(t) * 10.6, 0, sin(t) * 9.0), wax)
	var cy := CylinderMesh.new(); cy.top_radius = .03; cy.bottom_radius = .04; cy.height = 1; cy.radial_segments = 7; cy.rings = 1; var q := _multi(cy, Mats.solid(Color(.58, .52, .40), .6), wax, 30)
func _candle(p: Vector3, wax: Array) -> void:
	var f := Node3D.new(); f.position = p; add_child(f); var s := SurfaceTool.new(); var sp := SphereMesh.new(); sp.radius = .017; sp.height = .085; sp.radial_segments = 6; sp.rings = 4; s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7: var a := rng.randf() * TAU; var r := .03 + .05 * i; var h := rng.randf_range(.14, .5) * (1.2 - i * .09); var o := Vector3(cos(a) * r, 0, sin(a) * r); wax.append(Transform3D(Basis.from_scale(Vector3(1, h, 1)), p + o + Vector3.UP * (h / 2 - .12))); s.append_from(sp, 0, Transform3D(Basis.IDENTITY, o + Vector3.UP * (h - .07)))
	var fl := Mats.mesh(s.commit(), Mats.glow(Color(1, .62, .25), 2.6), Vector3.ZERO, f); fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var l := Mats.omni(FIRE, 2.6, 9.0, Vector3(0, 1.0, 0), f); l.distance_fade_enabled = true; l.distance_fade_begin = 20; l.distance_fade_length = 6
	lamps.append({ pos = p, light = l, flame = fl, on = true, near = false, k = 1.0, hall = p.z > 4.9 * C and p.z < 6.9 * C and absf(p.x) < 6, boss = p.z < 12 })

func _altars() -> void:
	var st := Mats.room(3, Color(.14, .14, .145), Color(.25, .24, .22))
	for i in 3:
		var n := Node3D.new(); n.position = mid(ALTARS[i]); add_child(n); Mats.cyl(1.25, 1.15, .16, st, Vector3(0, .08, 0), n); Mats.box(Vector3(1.5, .82, .8), st, Vector3(0, .57, 0), n); Mats.box(Vector3(1.75, .12, 1.0), st, Vector3(0, 1.02, 0), n); Mats.collider(Vector3(1.75, 1.1, 1.0), Vector3(0, .55, 0), n); Mats.cyl(.20, .36, .20, Mats.solid(Color(.20, .15, .08), .4, .6), Vector3(0, 1.18, 0), n)
		for s in [-1, 1]: Mats.prop("skull_candle", n, Vector3(.64 * s, 1.08, .1), -.3 * s, .5, false, Color(.34, .29, .22))
		var g := Mats.mesh(Mats.plane(), Mats.shader("ring", { mode = 5, color = COLD, prog = 1.0, power = .35 }), Vector3(0, .05, 0), n); g.scale = Vector3(2.5, 1, 2.5); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var l := Mats.omni(COLD, 1.3, 8, Vector3(0, 2.3, 0), n); var d := { node = n, ring = g, light = l, lit = false, won = false }; altars.append(d); d.inter = m.add_inter(global_position + n.position, 2.3, "ACENDER ALTAR", _kindle.bind(i), 1.1, n)

func _chamber() -> void:
	var st := Mats.room(3, Color(.11, .11, .115), Color(.21, .20, .19)); for s in [-1, 1]: for z in [-6.6, 0.0, 6.6]: Mats.cyl(.62, .55, 7.6, st, Vector3(9.4 * s, 3.8, z), self); Mats.cyl(.85, .85, .4, st, Vector3(9.4 * s, .2, z), self); Mats.collider(Vector3(1.2, 4, 1.2), Vector3(9.4 * s, 2, z), self)
	var g := Mats.mesh(Mats.plane(), Mats.shader("ring", { mode = 7, color = Color(.75, .16, .10), prog = 1.05, power = .35 }), Vector3(0, .03, 0), self); g.scale = Vector3(7.5, 1, 7.5); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var xf := [] # parede do fundo: braços pedindo colo
	for i in 24: var a := rng.randf_range(-1, 1); xf.append(Transform3D(Basis.looking_at(-Vector3(rng.randf_range(-.5, .5) - a * .4, rng.randf_range(-.3, .6), 1).normalized(), Vector3.UP, false).scaled_local(Vector3.ONE * rng.randf_range(1.1, 1.7)), Vector3(a * 7.5, rng.randf_range(.4, 4.2) * (1.15 - absf(a) * .6), -3.02 * C)))
	var wall := hands(self, xf, .25); wall.visibility_range_end = 34
	var n := Mats.mesh(Mats.quad(), Mats.shader("ring", { mode = 5, color = Color(.9, .35, .12), prog = 1.0, power = .5 }), Vector3(0, 4.6, -2.98 * C), self); n.scale = Vector3(2.6, 2.6, 1)

# ---- braços
static func arm_mesh() -> Mesh:
	if not _kit.has("arm"): var o: Node = load("res://assets/spectres/braco.glb").instantiate(); _kit.arm = o.find_children("*", "MeshInstance3D", true, false)[0].mesh; o.free()
	return _kit.arm
static func arm_mat() -> Material:
	if not _kit.has("armm"): _kit.armm = Mats.shader("arm")
	return _kit.armm
static func aim(d: Vector3) -> Basis: return Basis.looking_at(-d.normalized(), Vector3.UP if absf(d.normalized().y) < .9 else Vector3.BACK)
## Um grupo de braços num desenho só. Cada um tem semente, cotovelo e garra próprios.
static func hands(par: Node, xf: Array, glow := 0.0) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = arm_mesh(); mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i]); mm.set_instance_color(i, Color.WHITE); mm.set_instance_custom_data(i, Color(randf(), randf_range(.1, .8), randf_range(.1, .6), glow))
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = arm_mat(); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; n.extra_cull_margin = 2; par.add_child(n); return n
## Braços que rasgam o chão, agarram o ar e voltam para baixo.
static func arms(par: Node, at: Vector3, r: float, count: int, size: float, dur: float) -> void:
	var l := []; var xf := []
	for i in (ceili(count * .6) if Soulfx.low() else count):
		var a := TAU * i / count + randf() * .5; var q := Vector3(cos(a), 0, sin(a)); var d := (Vector3.UP * 1.6 - q * randf_range(.1, .8)).normalized()
		l.append({ at = at + q * r * sqrt(randf_range(.25, 1)), b = aim(d).rotated(d, randf() * TAU), d = d, s = size * randf_range(.75, 1.1), t0 = randf() * .12 }); xf.append(Transform3D(Basis.IDENTITY, at - Vector3.UP * 3))
	var n := hands(par, xf, .8); n.top_level = true; n.global_transform = Transform3D.IDENTITY; var w := n.create_tween()
	w.tween_method(func(v: float):
		for i in l.size():
			var e: Dictionary = l[i]; var o: float = smoothstep(e.t0, e.t0 + .14, v) * (1 - smoothstep(.80, 1, v)); var b: Basis = e.b
			n.multimesh.set_instance_transform(i, Transform3D(b.scaled_local(Vector3.ONE * e.s), e.at - e.d * e.s * .68 * (1 - o)))
		, 0.0, 1.0, dur)
	w.tween_callback(n.queue_free)

## Pedra solta, sete lados tortos.
static func _rock() -> ArrayMesh:
	if _kit.has("rock"): return _kit.rock
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); var v := func(i: int, j: int) -> Vector3: i = i % 6; var t := PI * j / 3.0; var a := TAU * i / 6.0; var k := 1.0 if j in [0, 3] else .78 + .22 * sin(i * 5.1 + j * 2.7); return Vector3(sin(t) * cos(a), cos(t) * .72, sin(t) * sin(a) * .85) * k
	for j in 3: for i in 6:
		for q in [[[i, j], [i + 1, j], [i + 1, j + 1]], [[i, j], [i + 1, j + 1], [i, j + 1]]]:
			var A: Vector3 = v.call(q[0][0], q[0][1]); var B: Vector3 = v.call(q[1][0], q[1][1]); var D: Vector3 = v.call(q[2][0], q[2][1]); var nn := (D - A).cross(B - A); if nn.length() < .0001: continue
			if nn.dot(A + B + D) < 0: nn = -nn; var T := B; B = D; D = T
			s.set_normal(nn.normalized()); s.add_vertex(A); s.add_vertex(B); s.add_vertex(D)
	_kit.rock = s.commit(); return _kit.rock
## Buraco na parede: rachadura, fundo negro e pedras em volta e no chão.
func _breach(list: Array, size: float) -> Dictionary:
	var hx := []; var rx := []
	for e in list:
		hx.append(Transform3D(aim(e.n).rotated(e.n, rng.randf() * TAU).scaled_local(Vector3(size, size, 1)), e.at + e.n * .012)); var u := Vector3(e.n.z, 0, -e.n.x); var k := 8 if size < 2 else 14
		for i in k: var a := TAU * i / k + rng.randf() * .4; rx.append(Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU).scaled_local(Vector3.ONE * size * rng.randf_range(.040, .085)), e.at + (u * cos(a) + Vector3.UP * sin(a)) * size * rng.randf_range(.31, .38)))
		for i in 4: rx.append(Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU).scaled_local(Vector3.ONE * rng.randf_range(.05, .13)), Vector3(e.at.x, -.06, e.at.z) + e.n * rng.randf_range(.08, .5) + u * rng.randf_range(-.4, .4)))
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = Mats.quad(); mm.instance_count = hx.size()
	for i in hx.size(): mm.set_instance_transform(i, hx[i]); mm.set_instance_custom_data(i, Color(rng.randf(), 0, 0, 0))
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; if not _kit.has("breach"): _kit.breach = Mats.shader("breach")
	n.material_override = _kit.breach; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.visible = false; add_child(n); var rk := _multi(_rock(), Mats.room(4, Color(.10, .10, .10), Color(.19, .185, .175)), rx, 24); rk.visible = false
	return { holes = n, rocks = rk, n = hx.size() }
func _open(b: Dictionary, k: float, glow: float) -> void:
	b.holes.visible = k > .01; b.rocks.visible = k > .35
	for i in b.n: var c: Color = b.holes.multimesh.get_instance_custom_data(i); c.g = k; c.b = glow; b.holes.multimesh.set_instance_custom_data(i, c)
func _chips(at: Vector3, n: Vector3, k := 1.0) -> void:
	Soulfx.motes(m, at + n * .1, Color(.20, .195, .18, 1), int(12 * k), Vector2(.05, .05), { direction = n + Vector3.UP * .3, spread = 50.0, initial_velocity_min = 1.5, initial_velocity_max = 5.0, gravity = Vector3(0, -12, 0), angular_velocity_max = 400.0 }, 0); Soulfx.smoke(m, at + n * .3, Color(.27, .265, .25), .32 * k, 2, 1.2)

func _trap(c: Vector2i) -> void:
	var l := []
	for d: Vector2i in DIRS:
		if ch(c + d) != ".": continue
		var n := Vector3(-d.x, 0, -d.y); var u := Vector3(n.z, 0, -n.x); var cnt := 4 if Game.opt.quality == 0 else 5
		for i in cnt: l.append({ at = mid(c) - n * C / 2 + u * ((i - (cnt - 1) / 2.0) * .66 + rng.randf_range(-.1, .1)) + Vector3.UP * ([1.25, .55, 1.85, .75, 1.45][i] + rng.randf_range(-.12, .12)), n = n, ph = rng.randf() * TAU, roll = rng.randf_range(-.7, .7), s = rng.randf_range(1.35, 1.7), wait = rng.randf() * .35 })
	var t := { c = c, arms = l, out = 0.0, hit = 0.0, hole = 0.0, freed = false, br = _breach(l, .62) }; t.mm = hands(self, l.map(func(e): return Transform3D(Basis.IDENTITY, e.at - e.n * 2)), .9); t.mm.visible = false; traps.append(t)
func _hands(dt: float) -> void:
	var p := here(); var head := p + Vector3.UP * 1.3
	for t in traps:
		var near: bool = (mid(t.c) - p).length() < 3.0 and not woke
		if near and t.hole <= 0:
			t.hole = .01; Sfx.at("slam", global_position + mid(t.c), 1.1, .9); Fx.kick(.5); for i in t.arms.size(): var e: Dictionary = t.arms[i]; m.later(e.wait * .6, func(): _chips(global_position + e.at, e.n); Sfx.at("knock", global_position + e.at, .7, randf_range(.6, .9)))
		if near and t.out <= 0:
			Sfx.at("growl", global_position + mid(t.c), .9, 1.3); Fx.kick(.3)
			if not m.tips.has("hands"): m.tips.hands = true; m.hud.toast("Mãos nas paredes! Ande pelo meio do túnel.", COLD, 4)
		if t.hole > 0 and t.hole < 1: t.hole = minf(1, t.hole + dt * 4); _open(t.br, t.hole, 1.0)
		if not near and t.out <= 0: continue
		t.out = move_toward(t.out, 1.35 if near else 0.0, dt * (3.6 if near else 1.3)); t.hit -= dt; t.mm.visible = t.out > .01
		if t.out <= 0: _open(t.br, 1, .35)
		for i in t.arms.size():
			var a: Dictionary = t.arms[i]; var o: float = smoothstep(a.wait, a.wait + 1.0, t.out); var d: Vector3 = (head - a.at).normalized(); var see := clampf(a.n.dot(d) * 3.0, 0, 1)
			var dir: Vector3 = (a.n * 1.3 + d * see * 1.1 + Vector3(sin(m.time * 1.7 + a.ph), cos(m.time * 1.3 + a.ph), sin(m.time * 2.1 + a.ph)) * .22).normalized(); var at: Vector3 = a.at - dir * .72 * a.s * (1 - o) - a.n * .03
			t.mm.multimesh.set_instance_transform(i, Transform3D(aim(dir).rotated(dir, a.roll + .2 * sin(m.time * 1.1 + a.ph)).scaled_local(Vector3.ONE * a.s), at))
			if t.hit <= 0 and o > .7: var tip: Vector3 = at + dir * .56 * a.s; if Vector2(tip.x - p.x, tip.z - p.z).length() < .42 and m.player.hurt(6.0 * Game.threat_dmg(), a.n): t.hit = 1.0; m.player.knock += a.n * 3.0; Sfx.at("choke", global_position + tip, .8)
		if t.out > 1.2 and not t.freed and not busy and not is_instance_valid(shade): t.freed = true; if traps.find(t) % 2 == 0: rouse(["alma"], Callable()) # às vezes o dono do braço vem junto

# ---- travessia
func tick(dt: float) -> void:
	if m.player.dead: return
	var p := here(); var sp := (p - was).length() / maxf(dt, .001); was = p; stir = lerpf(stir, clampf(sp / 4.0, .05, 1), minf(1, dt * 4)); water.set_shader_parameter("who", m.player.global_position); water.set_shader_parameter("stir", stir)
	_flames(dt, p); _hands(dt); drip -= dt; if drip <= 0: drip = randf_range(5, 10); Sfx.play(["whisper", "creak", "cry", "knock", "chain"].pick_random(), .35, .7)
	var c := cell(p)
	if ch(c) != "." and not seen.has(c): seen[c] = true; if ch(c) == "#": steps += 1
	if busy: _feed(dt); _herd(dt); if alive <= 0: busy = false; m.fighting = false; Sfx.music("loop_rift", .0); Sfx.play("reward", .5, .8); shade_t = maxf(shade_t, 9); var cb := done; done = Callable(); if cb.is_valid(): cb.call()
	if busy: m._goal(); return
	if woke: _herd(dt); return
	_stalk(dt); _vigil(dt, p)
	if ambush < AMBUSH.size() and steps >= AMBUSH[ambush] and ch(c) == "#" and not is_instance_valid(shade):
		var r: Array = m.roster; ambush += 1; rouse([["alma", "alma"], ["alma", r[1]], ["alma", "alma", "alma"], [r[0], "alma", "alma"], ["alma", r[2], "alma"], ["alma", "alma", r[3]]][ambush - 1], Callable())
	if opened and ch(c) == "B" and p.z < 1.9 * C: _wake()

func _flames(dt: float, p: Vector3) -> void:
	for i in lamps.size():
		var l: Dictionary = lamps[i]; var d: float = Vector2(l.pos.x - p.x, l.pos.z - p.z).length()
		if l.on and not l.hall and not l.boss:
			if d < 2.3: l.near = true
			elif l.near: snuff(l); if not m.tips.has("snuff"): m.tips.snuff = true; m.hud.toast("As velas se apagam quando você passa. Algo vem atrás.", COLD, 4)
		l.k = move_toward(l.k, 1.0 if l.on else 0.0, dt * 2.5); l.light.visible = l.k > .01; l.flame.visible = l.on; if l.on: l.light.light_energy = 3.4 * l.k * (1 + .14 * sin(m.time * 11 + i * 2) + .09 * sin(m.time * 23 + i)); l.flame.scale.y = 1 + .15 * sin(m.time * 17 + i)
		else: l.light.light_energy = 3.4 * l.k
func snuff(l: Dictionary) -> void:
	l.on = false; l.near = false; var at: Vector3 = global_position + l.pos + Vector3.UP * .5; Sfx.at("breath", at, .9, 1.4); Soulfx.smoke(m, at, Color(.22, .24, .25), .22, 2, 1.3)
func relight(boss := false) -> void:
	for l in lamps: if l.boss == boss and not l.on: l.on = true; Fx.spark(global_position + l.pos + Vector3.UP * .5, FIRE, .5, .6)
func dark() -> void: for l in lamps: if l.boss and l.on: snuff(l)

## Os fantasmas perseguem por dentro da pedra: quem fica sem linha de visão atravessa a parede.
func _herd(dt: float) -> void:
	var pp := m.player.global_position
	for f: Foe in get_tree().get_nodes_in_group("foes"):
		if f.big: continue
		f.home = Vector3(pp.x, f.home.y, pp.z); f.bounds = 11; if f.spawn_t > 0: continue
		var d := f.to_player(); var L := d.length(); var inside := not walk(cell(f.global_position - global_position)); var t: float = f.get_meta("lost", 0.0)
		t = t + dt if inside or L > .7 and not m.player.clear_line(pp + Vector3.UP * 1.3, f.global_position + Vector3.UP * 1.3) else 0.0; f.set_meta("lost", t)
		if L > .7 and (t > .5 or f.weak and L > 4.5): f.position += d / L * dt * (2.4 if f.weak else 3.6)
		if f.get_meta("in", false) and not inside: var at := f.global_position + Vector3.UP * 1.3; Fx.ring(f.global_position, f.tint, 1.8, .45, 1.2); Fx.spark(at, f.tint, 1.0, .5); Soulfx.smoke(m, at, f.tint.darkened(.5), .5, 2, .8); Sfx.at("portal", at, .5, 1.6)
		f.set_meta("in", inside)

## Uma leva: cada um arrebenta um caixão da parede ou atravessa a pedra.
func rouse(plan: Array, cb: Callable) -> void:
	busy = true; done = cb; alive = plan.size(); m.fighting = true; m.wave = []; m.wave_alive = 1; m.wave_t = 9e9; m._goal(); pend = plan.duplicate(); pend_t = .3; _hush(); Sfx.play("lock", .6, .6); Sfx.play("door_slam", .5, .7); Fx.kick(.25); Sfx.music("loop_rift", .85); _banish()
## Entram aos poucos: nunca mais que cinco de pé ao mesmo tempo.
func _feed(dt: float) -> void:
	pend_t -= dt; if pend.is_empty() or pend_t > 0 or alive - pend.size() >= (4 if Soulfx.low() else 5): return
	pend_t = randf_range(.8, 1.3); _burst(pend.pop_front())
func _pick() -> Dictionary:
	var p := here(); var fw := -m.player.cam.global_basis.z; fw.y = 0; fw = fw.normalized(); var b := {}; var bs := 1e9
	for t in coffins:
		if t.used: continue
		var d: Vector3 = t.pos + t.n * .9 - p; d.y = 0; var L := d.length(); if L < 1.8 or L > 9 or not m.player.clear_line(m.player.global_position + Vector3.UP * 1.4, global_position + t.pos + t.n * .6 + Vector3.UP * .3): continue
		var s := absf(L - 4.0) + (1 - fw.dot(d / L)) * 5 + randf(); if s < bs: bs = s; b = t
	return b
func _burst(k: String) -> void:
	var t := _pick() if k != "alma" or randf() < .4 else {}; var p := here()
	if t.is_empty():
		if k == "alma" and ch(cell(p)) in ["#", "S"] and randf() < .45 and _from_water(k): return
		if _from_wall(k): return
		var a := randf() * TAU; var q := p + Vector3(cos(a), 0, sin(a)) * 4.5; Fx.sigil(global_position + q, COLD, 1.4, 1.5); _spawn(k, global_position + q); return
	t.used = true; var at: Vector3 = global_position + t.pos; var n: Vector3 = t.n; var x: Transform3D = t.mm.get_instance_transform(t.i); var box := Node3D.new(); add_child(box); box.transform = x; m.hud.warn_from(box); var wood := _wood(); Mats.mesh(Graveyard._coffin(false), wood, Vector3.ZERO, box); var lid := Mats.mesh(Graveyard._coffin_lid(), wood, Vector3(0, .47, 0), box); t.mm.set_instance_transform(t.i, Transform3D(Basis.from_scale(Vector3.ONE * .0001), x.origin))
	var l := Mats.omni(COLD, 0, 5.5, Vector3(0, .4, 0), box); Sfx.at("knock", at, 1.3, .8); Sfx.at("charge", at, .7, .7); var p0 := box.position
	var w := box.create_tween(); w.tween_method(func(v: float): box.position = p0 + n * .28 * v + Vector3(randf_range(-1, 1), randf_range(-.3, 1), randf_range(-1, 1)) * .03 * (.3 + v); l.light_energy = 4.0 * v * v; if randf() < .2: Fx.spark(at + n * .4, COLD, .35, .4), 0.0, 1.0, .9)
	w.tween_callback(func():
		var g := at + n * .9; Sfx.at("slam", at, 1.2, 1.1); Sfx.at("burst", at, .9, .8); Fx.kick(.45); Fx.flash(at + n * .6 + Vector3.UP * .4, COLD, 9, 9, .5); Fx.ring(Vector3(g.x, global_position.y, g.z), COLD, 2.6, .5, 1.6); Soulfx.motes(m, at + n * .3, Color(.16, .10, .06, 1), 30, Vector2(.11, .07), { direction = n + Vector3.UP * .4, spread = 45.0, initial_velocity_min = 2.5, initial_velocity_max = 6.5, gravity = Vector3(0, -12, 0), angular_velocity_max = 400.0 }, 0); Soulfx.smoke(m, at + n * .5, Color(.30, .29, .26), .6, 4, 1.1); _fling(lid, n); _spawn(k, Vector3(g.x, global_position.y, g.z)))
	w.tween_property(l, "light_energy", .8, 1.2); w.tween_interval(8); w.tween_property(l, "light_energy", 0.0, 2)
## Ponto livre a uns passos do caçador, de preferência à frente.
func _spot(lo: float, hi: float) -> Vector3:
	var p := here(); var fw := -m.player.cam.global_basis.z; var a0 := atan2(fw.x, fw.z); var eye := m.player.global_position + Vector3.UP * 1.3
	for i in 14:
		var a := a0 + randf_range(-.5, .5) * (1 + i * .45); var q := p + Vector3(sin(a), 0, cos(a)) * randf_range(lo, hi); if walk(cell(q)) and m.player.clear_line(eye, global_position + Vector3(q.x, 1.3, q.z)): return Vector3(q.x, 0, q.z)
	return Vector3.INF
## Sobe da água: bolhas, mãos tateando e o corpo encharcado atrás delas.
func _from_water(k: String) -> bool:
	var q := _spot(3.0, 5.5); if q == Vector3.INF or not ch(cell(q)) in ["#", "S"]: return false
	var at := global_position + q; for i in 3: m.later(.18 * i, func(): Fx.ring(at, COLD, 1.0 + i * .7, .7, .9); Sfx.at("knock", at, .5, .5 + .1 * i))
	arms(m, at - Vector3.UP * .1, .45, 5, 1.25, 1.9); Soulfx.smoke(m, at + Vector3.UP * .2, Color(.14, .26, .26), .5, 3, 1.4); m.later(.55, func(): _spawn(k, at, true); Soulfx.motes(m, at + Vector3.UP * .2, Color(.35, .60, .60, .8), 22, Vector2(.03, .06), { direction = Vector3.UP, spread = 35.0, initial_velocity_min = 2.0, initial_velocity_max = 4.5, gravity = Vector3(0, -10, 0) })); return true
## Estoura a parede mais próxima e sai andando de dentro dela.
func _from_wall(k: String) -> bool:
	for i in 10:
		var q := _spot(2.2, 7.0); if q == Vector3.INF: continue
		var c := cell(q); var ds := DIRS.filter(func(d): return ch(c + d) == "."); if ds.is_empty(): continue
		var d: Vector2i = ds.pick_random(); var n := Vector3(-d.x, 0, -d.y); var u := Vector3(n.z, 0, -n.x); var w := mid(c) - n * C / 2 + u * randf_range(-.7, .7); var e := { at = w + Vector3.UP * 1.05, n = n }; var br := _breach([e], 2.3); var g: Vector3 = global_position + e.at
		Sfx.at("knock", g, 1.3, .6); var tw := create_tween(); tw.tween_method(func(v: float): _open(br, v, v); if randf() < .12: _chips(g, n, .4), 0.0, .45, .7)
		tw.tween_callback(func():
			Sfx.at("slam", g, 1.3, .8); Sfx.at("burst", g, .8, .7); Fx.kick(.5); Fx.flash(g + n * .5, COLD, 7, 8, .45); _chips(g, n, 2.5); Soulfx.smoke(m, g + n * .6, Color(.28, .275, .26), .7, 4, 1.3); _spawn(k, global_position + w + n * .95))
		tw.tween_method(func(v: float): _open(br, v, 1.0), .45, 1.0, .18).set_trans(Tween.TRANS_BACK); tw.tween_interval(14); tw.tween_method(func(v: float): _open(br, 1.0, v), 1.0, .15, 3.0); return true
	return false
func _fling(o: Node3D, n: Vector3) -> void:
	o.reparent(self); var a := o.position; var b := Vector3(a.x, .10, a.z) + n * 1.5; var r := o.rotation; var w := o.create_tween(); w.tween_method(func(v: float): o.position = a.lerp(b, v) + Vector3.UP * 1.6 * v * (1 - v); o.rotation = r + Vector3(v * .2, v * .9, TAU * v), 0.0, 1.0, .6); w.tween_callback(func(): Sfx.at("bodyfall", o.global_position, .8, .9))
func _spawn(k: String, at: Vector3, wet := false) -> void:
	if m.over or m.player.dead: return
	var f: Foe
	if k == "alma":
		f = Mourner.new(); m.add_child(f); f.setup(m, m.player, at); f.gone.connect(m._foe_gone); f.speed_k = 1.0 + .05 * (Game.threat - 1); f.spawn_t = 1.1; var v := m.player.global_position - at; f.rotation.y = atan2(v.x, v.z); Sfx.at("cry", at, .8, randf_range(.75, 1.0))
		if wet: f.rise = 1.1
	else: f = m.spawn(k, at, at, 11)
	f.gone.connect(func(_f, _c): alive -= 1)

# ---- altares
func _kindle(i: int) -> void:
	var a: Dictionary = altars[i]; a.lit = true; var at: Vector3 = global_position + a.node.position; Sfx.play("burst", .8, .8); Sfx.play("reward", .6, .7); Fx.flash(at + Vector3.UP * 1.6, FIRE, 12, 12, .7); Fx.ring(at, FIRE, 6, .8, 2); Fx.kick(.4); Soulfx.crack(m, at, FIRE, 3.2, 3.0)
	for q in [Vector2(.42, .75), Vector2(.28, .50)]: var fl := Soulfx.flame(a.node, at + Vector3.UP * 1.22, Color(1, .50, .10), Color(.75, .08, .01), q, 0); fl.material_override.set_shader_parameter("power", 1.15)
	Soulfx.motes(a.node, at + Vector3.UP * 1.5, FIRE, 16, Vector2(.025, .05), { one_shot = false, explosiveness = 0.0, lifetime = 1.6, gravity = Vector3(0, 1.0, 0), initial_velocity_min = .2, initial_velocity_max = .9, emission_sphere_radius = .25 }); a.light.light_color = FIRE; a.light.light_energy = 3.4; a.light.omni_range = 10; a.ring.material_override.set_shader_parameter("color", FIRE); relight(); m.hud.toast("O fogo acordou os mortos. Defenda o altar!", FIRE, 3.5)
	var r: Array = m.roster; var plan: Array = [["alma", "alma", r[0], "alma"], ["alma", r[1], "alma", r[0], "alma"], ["alma", "alma", r[3], "alma", r[2], "alma"]][lit]; if Game.threat >= 4: plan.append_array(["alma", "alma"])
	rouse(plan, func(): a.won = true; lit += 1; _won())
func _won() -> void:
	m.gain(int(45 * Game.threat_loot()), 4, m.player.global_position + Vector3.UP * 2); m.player.heal(18); var g: MeshInstance3D = slab.get_node("sel%d" % (lit - 1)); g.material_override.set_shader_parameter("power", 1.6); m._goal()
	if lit < 3: m.hud.toast("Altar %d de 3. Uma trava da câmara se soltou." % lit, FIRE, 3.5); return
	opened = true; m.hud.toast("A pedra da câmara está descendo. Siga para o norte.", FIRE, 5); Sfx.play("door_slam", 1, .5); Sfx.play("creak", 1, .5); Fx.kick(.6); gate.queue_free(); slab.create_tween().tween_property(slab, "position:y", -3.1, 3.0).set_trans(Tween.TRANS_QUAD)

# ---- a vigília: amortalhados que não atacam, só ficam no fim do túnel e somem quando se chega perto
func _vigil(dt: float, p: Vector3) -> void:
	for v in vigil.duplicate():
		var n: SpectreModel = v.node; var L: float = Vector2(n.position.x - p.x, n.position.z - p.z).length(); v.t -= dt; n.position += v.go * dt; n.mat.set_shader_parameter("alpha", .85 * clampf((v.t0 - v.t) * 1.4, 0, 1) * clampf(v.t, 0, 1))
		if L < 4.6 or v.t <= 0 or not walk(cell(n.position)): vigil.erase(v); _gone(n, L < 4.6)
	vigil_t -= dt; if vigil_t > 0 or not vigil.is_empty() or is_instance_valid(shade) or ch(cell(p)) != "#": return
	vigil_t = 1.5; var fw := -m.player.cam.global_basis.z; var d := Vector2i(roundi(fw.x), 0) if absf(fw.x) > absf(fw.z) else Vector2i(0, roundi(fw.z)); var c := cell(p); var k := 0
	while k < 4 and walk(c + d * (k + 1)): k += 1
	if k < 3: return
	k = 3
	vigil_t = randf_range(11, 19); var side := Vector3(-d.y, 0, d.x); var away := Vector3(d.x, 0, d.y); var walks := randf() < .5; Sfx.at("whisper", global_position + mid(c + d * k), 1.3, .7)
	for i in (2 if Soulfx.low() else 3):
		var n := Mourner.model(); add_child(n); n.position = mid(c + d * k) + side * (i - 1) * .95 - away * (.5 * absf(i - 1)); n.rotation.y = atan2(away.x, away.z) + (0.0 if walks else PI); n.mat.set_shader_parameter("alpha", 0.0); n.mat.set_shader_parameter("gain", 1.7); n.mat.set_shader_parameter("rim", 1.6); n.set_pose(Wraith.P.idle if not walks else Mourner.WALK, 40); vigil.append({ node = n, t = 7.0, t0 = 7.0, go = away * .9 if walks else Vector3.ZERO })
func _gone(n: SpectreModel, near: bool) -> void:
	if near: Sfx.at("breath", n.global_position, 1.0, .8); Soulfx.smoke(m, n.global_position + Vector3.UP, Color(.16, .30, .30), .5, 3, 1.1)
	var w := n.create_tween(); w.tween_method(func(v: float): n.mat.set_shader_parameter("dissolve", v), 0.0, 1.0, .6); w.tween_callback(n.queue_free)
func _hush() -> void:
	for v in vigil: _gone(v.node, false)
	vigil.clear()

# ---- a perseguidora: vem pelas costas, por dentro das paredes, e se desfaz quando a lanterna a encara
func _banish() -> void: if is_instance_valid(shade): _fade(1.0)
func _fade(from: float) -> void:
	var s := shade; shade = null; var w := s.create_tween(); w.tween_method(func(v: float): s.mat.set_shader_parameter("dissolve", v), minf(from, .9) if from < 1 else .1, 1.0, .5); w.tween_callback(s.queue_free)
func _stalk(dt: float) -> void:
	if m.switching or m.player.locked: return
	var p := here()
	if not is_instance_valid(shade):
		shade_t -= dt; if shade_t > 0 or ch(cell(p)) != "#": return
		var bk := m.player.cam.global_basis.z; bk.y = 0; shade = Mother.model(); add_child(shade); shade.scale = Vector3.ONE * .74; shade.position = p + bk.normalized() * 11; shade.mat.set_shader_parameter("gain", .32); shade.mat.set_shader_parameter("rim_col", Color(.55, .13, .05)); shade.set_pose(Mother.REACH, 40); shade_lit = 0; shade_beat = 0; Sfx.at("cry", shade.global_position, 1.2, .6); Sfx.play("heart", .8); return
	var d := p - shade.position; d.y = 0; var L := d.length(); shade.rotation.y = lerp_angle(shade.rotation.y, atan2(d.x, d.z), minf(1, dt * 5)); var to := -d / maxf(L, .01); var fw := -m.player.cam.global_basis.z; fw.y = 0
	var lit_now := L < 12 and fw.normalized().dot(to) > .86 and m.player.clear_line(m.player.global_position + Vector3.UP * 1.5, shade.global_position + Vector3.UP * 1.5)
	shade_lit = maxf(0, shade_lit + (dt if lit_now else -dt * .25)); shade.position += d / maxf(L, .01) * dt * (.5 if lit_now else 2.0 + .25 * lit); shade.mat.set_shader_parameter("alpha", 1 - .7 * clampf(shade_lit / 1.1, 0, 1)); shade_beat -= dt
	if shade_beat <= 0: shade_beat = clampf(L * .11, .35, 1.2); Sfx.play("heart", clampf(1.3 - L * .09, .3, 1.1)); if L < 7: m.hud.warn_from(shade); m.player.lamp.visible = true
	if L < 6: m.player.lamp.light_energy = 5.0 * (.35 + .65 * float(randf() > .25))
	if shade_lit > 1.1:
		Sfx.at("scream", shade.global_position, 1, .7); Fx.spark(shade.global_position + Vector3.UP * 1.6, Color(1, .5, .25), 1.6, .8); m.gain(0, 3, shade.global_position + Vector3.UP * 2); if not m.tips.has("shade"): m.tips.shade = true; m.hud.toast("A luz de frente a desfaz. Ela vai voltar.", FIRE, 4)
		_rest(shade_lit)
	elif L < 1.35:
		Sfx.play("scream", 1.1, .8); Sfx.play("sting", 1); m.hud_glitch(.7); Fx.kick(.9); m.player.hurt(16.0 * Game.threat_dmg(), d.normalized()); m.player.add_corruption(8); for l in lamps: if l.on and not l.boss and not l.hall and l.pos.distance_to(p) < 12: snuff(l)
		if not m.tips.has("shade2"): m.tips.shade2 = true; m.hud.toast("Ela vem pelas costas. Ouça o coração e vire-se com a lanterna.", FIRE, 5)
		_rest(.1)
func _rest(k: float) -> void: _fade(.1); shade_t = randf_range(15, 24) - 2 * lit; m.player.lamp.light_energy = 5.0

## A Mãe desperta: a pedra sobe de volta e as velas da câmara se acendem uma a uma.
func _wake() -> void:
	_hush()
	woke = true; _banish(); m.player.area = Rect2(-3.3 * C, -2.85 * C, 6.6 * C, 5.7 * C - .2); slab.create_tween().tween_property(slab, "position:y", 0.0, .5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC); Mats.collider(Vector3(C, 4, .6), slab.position * Vector3(1, 0, 1) + Vector3(0, 2, 0), self); Sfx.play("door_slam", 1.1, .6); Fx.kick(.6); var at := global_position + Vector3(0, 0, -5.4)
	for i in 5: m.later(.35 * i, func(): Fx.ring(at, FIRE, 1.6 + i * .9, .6, 1.3); Sfx.at("knock", at, 1.2, .55 + .06 * i); Fx.kick(.15 + .07 * i); arms(m, at, .8 + i * .4, 4, 1.5, 2.6 - .3 * i))
	m.later(1.7, func(): Soulfx.crack(m, at, Color(1, .35, .15), 5.0, 4.0); Soulfx.flames(m, at, Color(1, .5, .1), Color(.7, .05, .02), 2.2, 1.1, 12, 1.8); Fx.pillar(at, FIRE, 1.6, 8, 1.2); Fx.flash(at + Vector3.UP * 2, FIRE, 14, 16, .8); m.wake_boss(at, Mother.new()))

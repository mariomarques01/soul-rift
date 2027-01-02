class_name Hospital extends Node3D
## O Hospital abandonado. Três quadros de luz religam o centro cirúrgico, onde o Cirurgião ainda opera.
## Cada letra do mapa é um cômodo; entre letras diferentes há parede, menos onde existe porta.
## Coordenadas locais: a sala de cirurgia fica na origem; o caçador entra pela recepção, ao sul (+Z).

const MAP := [
	"..OOOOOOO..",
	"..OOOOOOO..",
	"..OOOOOOO..",
	"..OOOOOOO..",
	"..OOOOOOO..",
	".MMMM#LLLL.",
	".MMMM#LLLL.",
	".MMMM#LLLL.",
	"###########",
	"#AAAA#BBBB#",
	"#AAAA#BBBB#",
	"#AAAA#BBBB#",
	"###########",
	"...RRRRR...",
	"...RRRRR...",
	"...RRRRR...",
]
const C := 3.6
const T := .12              # meia espessura da parede
const DH := 2.35            # altura das portas
const TOP := { "#": 3.0, "A": 3.3, "B": 3.3, "M": 3.2, "L": 3.2, "R": 3.5, "O": 5.8 }
const START := Vector3(0, 0, 46.4)
## célula de um lado, célula do outro, largura
const DOORS := [[Vector2i(5, 13), Vector2i(5, 12), 2.6], [Vector2i(2, 11), Vector2i(2, 12), 1.7], [Vector2i(4, 10), Vector2i(5, 10), 1.7], [Vector2i(1, 10), Vector2i(0, 10), 1.7], [Vector2i(8, 11), Vector2i(8, 12), 1.7], [Vector2i(6, 10), Vector2i(5, 10), 1.7], [Vector2i(9, 10), Vector2i(10, 10), 1.7], [Vector2i(4, 6), Vector2i(5, 6), 1.7], [Vector2i(2, 7), Vector2i(2, 8), 1.7], [Vector2i(6, 6), Vector2i(5, 6), 1.7], [Vector2i(8, 7), Vector2i(8, 8), 1.7], [Vector2i(5, 4), Vector2i(5, 5), 2.6]]
const GATE := 9.0           # porta dupla da cirurgia
## posição no chão, para onde o quadro olha, cômodo
const PANELS := [[Vector3(-7.2, 0, 23.52), Vector3(0, 0, 1), "A"], [Vector3(7.2, 0, 23.52), Vector3(0, 0, 1), "B"], [Vector3(-16.08, 0, 14.4), Vector3(1, 0, 0), "M"]]
const MEDS := Vector3(15.7, 0, 12.0)
const BEDS := [[-14.9, 24.75, 0], [-12.3, 24.75, 0], [-9.7, 24.75, 0], [-4.4, 24.75, 0], [-14.9, 32.85, 1], [-13.0, 32.85, 1], [-7.9, 32.85, 1], [-5.2, 32.85, 1]] # x, z, cabeceira ao sul
const TUBES := [[0, 12, 1], [2, 12, 0], [4, 12, 1], [6, 12, 0], [8, 12, 1], [10, 12, 0], [0, 10, 0], [10, 10, 1], [0, 8, 1], [2, 8, 0], [5, 8, 1], [8, 8, 0], [10, 8, 1], [5, 10, 0], [5, 6, 1]]
const AMBUSH := [7, 17]     # trechos novos de corredor até cada emboscada
const COLD := Color(.62, .95, .86)
const SICK := Color(.55, .95, .62)
const SPOT := Color(1.0, .93, .74)
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const BONE := Color(.52, .55, .50, 1)
const STEEL := Color(.34, .36, .37, .5)
const LINEN := Color(.50, .50, .45, 0)

var m: Mission
var rng := RandomNumberGenerator.new()
var grid: AStarGrid2D
var solids: Array = []      # móveis: Rect2 no chão
var walls: Array = []       # paredes: Rect2 no chão
var rooms := {}             # letra -> Node3D com tudo o que há dentro
var portals: Array = []     # {a, b, pos}: portas, para saber que cômodo se vê
var chunks := {}
var lamps: Array = []       # {pos, light, i, zone, mode, k, seed}
var glow_mm: MultiMesh
var beds: Array = []
var doors: Array = []       # gavetas do necrotério
var veils: Array = []       # cortinas
var panels: Array = []
var sheets := {}            # cômodo -> {lie, sit, xf}
var lit := 0
var opened := false
var woke := false
var busy := false
var alive := 0
var done := Callable()
var seen := {}
var steps := 0
var ambush := 0
var black := 0.0            # apagão em andamento
var gate: StaticBody3D
var leaves: Array = []
var gate_lamp: MeshInstance3D
var xray: ShaderMaterial
var gallery: ShaderMaterial
var chair: Node3D
var chair_t := 10.0
var odd := 7.0
var clouds: Array = []      # gás anestésico
# foco cirúrgico
var head: Node3D
var beam: MeshInstance3D
var pool: MeshInstance3D
var spot_l: OmniLight3D
var spot := Vector3.ZERO
var spot_k := .35
# a Enfermeira
var nurse: SpectreModel
var nurse_t := 14.0
var nurse_lit := 0.0
var nurse_age := 0.0
var nurse_beat := 1.5
static var _kit := {}

static func build(mission: Mission, at: Vector3) -> Hospital:
	var g := Hospital.new(); g.m = mission; g.position = at; mission.add_child(g); g._make(); return g

static func ch(c: Vector2i) -> String: return MAP[c.y][c.x] if c.y >= 0 and c.y < MAP.size() and c.x >= 0 and c.x < 11 else "."
static func mid(c: Vector2i) -> Vector3: return Vector3((c.x - 5) * C, 0, (c.y - 2) * C)
static func cell(p: Vector3) -> Vector2i: return Vector2i(roundi(p.x / C) + 5, roundi(p.z / C) + 2)
static func door(a: Vector2i, b: Vector2i) -> float:
	for d in DOORS: if d[0] == a and d[1] == b or d[0] == b and d[1] == a: return d[2]
	return 0.0
func here() -> Vector3: return m.player.global_position - global_position

# ---- caminhos
## O que ocupa o piso, sem montar a cena (os testes usam).
func plan() -> void:
	for b in BEDS: for s in [1, -1]: solids.append(Rect2(b[0] * s - .55, b[1] - 1.05, 1.1, 2.1))
	for r in [Rect2(-15.2, 9.1, 8.9, .75), Rect2(-12.5, 14.6, 1.0, 2.2), Rect2(-8.1, 14.6, 1.0, 2.2), # necrotério
		Rect2(15.5, 11.1, .6, 1.8), Rect2(7.9, 13.3, 1.1, 2.3), Rect2(3.0, 19.0, 3.6, .7), Rect2(11.2, 19.0, 4.6, .7), # laboratório
		Rect2(-7.6, 41.9, 3.9, 1.0), Rect2(4.0, 40.4, 3.4, .7), Rect2(4.0, 43.2, 3.4, .7), Rect2(-8.8, 45.6, .7, 2.4), # recepção
		Rect2(-8.0, 36.7, 2.1, .8), Rect2(10.6, 20.1, 2.1, .8), Rect2(-17.75, 31.2, .8, 2.1), Rect2(17.1, 24.4, .7, 1.9), # corredores
		Rect2(-1.0, -7.9, 2.0, 1.1), Rect2(-3.9, -8.3, 1.2, .8), Rect2(2.6, -8.3, 1.3, .8), Rect2(-12.3, -5.0, .7, 3.2), Rect2(11.6, -4.6, .7, 3.2)]: solids.append(r)
	for y in MAP.size(): for x in 11:
		var c := Vector2i(x, y); if ch(c) == ".": continue
		for i in 4:
			var n: Vector2i = c + DIRS[i]; if ch(n) == ch(c) or ch(n) != "." and i in [0, 3]: continue # cada parede uma vez
			var o := mid(c) + Vector3(DIRS[i].x, 0, DIRS[i].y) * C / 2; var w := door(c, n); var flat: bool = DIRS[i].x == 0
			for q in ([[0.0, C + .24]] if w == 0 else [[-(C + w) / 4, (C - w) / 2], [(C + w) / 4, (C - w) / 2]]): var s := Vector2(q[1], T * 2) if flat else Vector2(T * 2, q[1]); var p := Vector2(o.x + (q[0] if flat else 0.0), o.z + (0.0 if flat else q[0])); walls.append(Rect2(p - s / 2, s))
	grid = AStarGrid2D.new(); grid.region = Rect2i(-20, -10, 41, 64); grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; grid.update()
	for r: Rect2 in solids + walls:
		var g := r.grow(.43); for z in range(ceili(g.position.y / .9), floori(g.end.y / .9) + 1): for x in range(ceili(g.position.x / .9), floori(g.end.x / .9) + 1): if grid.region.has_point(Vector2i(x, z)): grid.set_point_solid(Vector2i(x, z))
	for z in range(-10, 54): for x in range(-20, 21): if ch(cell(Vector3(x, 0, z) * .9)) == ".": grid.set_point_solid(Vector2i(x, z))
func _node(v: Vector3) -> Vector2i: return Vector2i(clampi(roundi(v.x / .9), -20, 20), clampi(roundi(v.z / .9), -10, 53))
func path(a: Vector3, b: Vector3) -> Vector3:
	var s := _node(a - global_position); var e := _node(b - global_position); if s == e: return b
	var was := [grid.is_point_solid(s), grid.is_point_solid(e)]; grid.set_point_solid(s, false); grid.set_point_solid(e, false); var q := grid.get_id_path(s, e, true); grid.set_point_solid(s, was[0]); grid.set_point_solid(e, was[1])
	return global_position + Vector3(q[1].x, 0, q[1].y) * .9 if q.size() > 1 else b

# ---- peças
static func _st() -> SurfaceTool: var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); return s
static func bx(s: SurfaceTool, size: Vector3, at: Vector3, c: Color, b := Basis.IDENTITY) -> void:
	var h := size / 2
	for i in 3: for g in [-1.0, 1.0]:
		var n := Vector3.ZERO; n[i] = g; var u := Vector3.ZERO; var v := Vector3.ZERO; u[(i + 1) % 3] = h[(i + 1) % 3]; v[(i + 2) % 3] = h[(i + 2) % 3]; if g < 0: var q := u; u = v; v = q
		var o := n * h; s.set_normal(b * n); s.set_color(c); for p in [o - u - v, o + u + v, o + u - v, o - u - v, o - u + v, o + u + v]: s.add_vertex(at + b * p)
static func tb(s: SurfaceTool, a: Vector3, e: Vector3, r: float, c: Color, n := 6) -> void:
	var d := (e - a).normalized(); var x := d.cross(Vector3.UP if absf(d.y) < .9 else Vector3.RIGHT).normalized(); var y := d.cross(x); s.set_color(c)
	for i in n: var k0 := x * cos(TAU * i / n) + y * sin(TAU * i / n); var k1 := x * cos(TAU * (i + 1) / n) + y * sin(TAU * (i + 1) / n); for q in [[k0, a], [k1, e], [k1, a], [k0, a], [k0, e], [k1, e]]: s.set_normal(q[0]); s.add_vertex(q[1] + q[0] * r)
static func wheel(s: SurfaceTool, at: Vector3, r: float, c: Color, ax := Vector3.RIGHT) -> void:
	var u := ax.cross(Vector3.UP).normalized(); for i in 12: var a := TAU * i / 12; var b := TAU * (i + 1) / 12; tb(s, at + (u * cos(a) + Vector3.UP * sin(a)) * r, at + (u * cos(b) + Vector3.UP * sin(b)) * r, r * .07 + .006, c, 4); if i % 2 == 0 and r > .15: tb(s, at, at + (u * cos(a) + Vector3.UP * sin(a)) * r, .004, c, 3)
static func stuff() -> Material:
	if not _kit.has("mat"): _kit.mat = Mats.shader("ward_prop")
	return _kit.mat
static func bed() -> Mesh:
	if _kit.has("bed"): return _kit.bed
	var s := _st(); for z in [-1.0, 1.0]: # cabeceira em -Z
		var h := 1.12 if z < 0 else .84; for x in [-.46, .46]: tb(s, Vector3(x, 0, z), Vector3(x, h, z), .019, BONE)
		tb(s, Vector3(-.46, h, z), Vector3(.46, h, z), .019, BONE); tb(s, Vector3(-.46, .5, z), Vector3(.46, .5, z), .016, BONE); for i in 4: var x := -.276 + i * .184; tb(s, Vector3(x, .5, z), Vector3(x, h, z), .009, BONE, 4)
	bx(s, Vector3(.92, .05, 2.0), Vector3(0, .46, 0), BONE); bx(s, Vector3(.90, .15, 1.9), Vector3(0, .565, 0), Color(.40, .38, .32, 0)); bx(s, Vector3(.58, .11, .34), Vector3(.03, .68, -.74), LINEN, Basis(Vector3.UP, .1)); _kit.bed = s.commit(); return _kit.bed
static func gurney() -> Mesh:
	if _kit.has("gurney"): return _kit.gurney
	var s := _st(); for x in [-.3, .3]:
		tb(s, Vector3(x, .78, -1.0), Vector3(x, .78, 1.0), .02, STEEL); tb(s, Vector3(x, .18, -.75), Vector3(x, .76, .55), .014, STEEL); tb(s, Vector3(x, .18, .75), Vector3(x, .76, -.55), .014, STEEL); tb(s, Vector3(x, .18, -.8), Vector3(x, .18, .8), .014, STEEL); tb(s, Vector3(x * 1.15, 1.0, -.6), Vector3(x * 1.15, 1.0, .5), .013, STEEL); for z in [-.6, .5]: tb(s, Vector3(x * 1.15, .78, z), Vector3(x * 1.15, 1.0, z), .010, STEEL, 4)
		for z in [-.75, .75]: wheel(s, Vector3(x, .09, z), .085, Color(.04, .04, .04, .5))
	bx(s, Vector3(.62, .10, 1.95), Vector3(0, .84, 0), Color(.12, .15, .14, 1)); _kit.gurney = s.commit(); return _kit.gurney
## Lençol sobre um corpo; `sit` 1: o corpo se sentou.
static func shroud(sit: float) -> Mesh:
	var key := "sh%.2f" % sit; if _kit.has(key): return _kit[key]
	var s := _st(); var P := []; var nu := 14; var nv := 26; var hip := .78
	for j in nv + 1:
		var q := j / float(nv) * 1.95 # dos pés à cabeça
		var c := Vector3(0, .66, .95 - q); var up := Vector3.UP
		if q > hip: var a := (q - hip) * 1.0; var an := sit * 1.42 * smoothstep(0.0, .30, a); var k := a; c = Vector3(0, .66, .95 - hip) + Vector3(0, sin(an) * k, -cos(an) * k); up = Vector3(0, cos(an), sin(an)); if sit > 0 and a > .86: c += Vector3(0, .0, .10 * sit * smoothstep(.86, 1.1, a))
		var row := []
		for i in nu + 1:
			var x := i / float(nu) * 2 - 1; var b := .03 + .16 * exp(-pow((q - 1.28) / .34, 2)) * sqrt(maxf(0, 1 - pow(x / .62, 2))) + .13 * exp(-pow((q - .62) / .42, 2)) * (exp(-pow((absf(x) - .28) / .19, 2))) + .17 * exp(-pow((q - .10) / .09, 2)) * exp(-pow((absf(x) - .2) / .15, 2)) + .21 * sqrt(maxf(0, 1 - pow((q - 1.72) / .15, 2) - pow(x / .26, 2))) + .012 * sin(x * 17 + q * 9) + .010 * sin(q * 21 - x * 5)
			var w := .46 * (1.0 if sit < .5 or q < hip else lerpf(1.0, .74, smoothstep(hip, 1.3, q))); var drop := maxf(0, absf(x) - .84) / .16; row.append(c + Vector3(x * w, 0, 0) + up * b - Vector3(0, drop * (.34 + .05 * sin(q * 13)), 0) * (1.0 if q < hip or sit < .5 else .25) - up * (drop * .2 * sit if q > hip else 0.0))
		P.append(row)
	s.set_color(Color(.56, .56, .51, 0)); for j in nv: for i in nu: for o in [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]: s.add_vertex(P[j + o[1]][i + o[0]])
	s.generate_normals(); _kit[key] = s.commit(); return _kit[key]
## Gaveta frigorífica: a porta na origem, a bandeja para trás.
static func drawer() -> Mesh:
	if _kit.has("drawer"): return _kit.drawer
	var s := _st(); var d := Color(.40, .43, .43, .5); bx(s, Vector3(.80, .68, .05), Vector3(0, 0, .025), d); bx(s, Vector3(.68, .56, .012), Vector3(0, 0, .055), Color(.46, .49, .49, .5)); bx(s, Vector3(.22, .035, .03), Vector3(0, .12, .09), Color(.10, .10, .10, .5)); for x in [-.10, .10]: bx(s, Vector3(.02, .03, .05), Vector3(x, .12, .07), Color(.10, .10, .10, .5))
	bx(s, Vector3(.16, .10, .01), Vector3(0, -.08, .063), Color(.55, .52, .42, 0)); bx(s, Vector3(.64, .03, 1.9), Vector3(0, -.26, -.97), STEEL); _kit.drawer = s.commit(); return _kit.drawer
static func blade() -> Mesh: # bisturi: a ponta em +Z
	if _kit.has("blade"): return _kit.blade
	var s := _st(); bx(s, Vector3(.020, .012, .24), Vector3(0, 0, -.14), Color(.42, .44, .46, .5)); var c := Color(.80, .84, .88, .5); s.set_color(c); for g in [-1.0, 1.0]: s.set_normal(Vector3(0, g, 0)); for p in [Vector3(-.022, .003 * g, -.03), Vector3(.022, .003 * g, -.03), Vector3(.004, 0, .22)]: s.add_vertex(p)
	_kit.blade = s.commit(); return _kit.blade
static func cone() -> Mesh: # facho: topo na origem, base em +Y 1
	if not _kit.has("cone"): var c := CylinderMesh.new(); c.bottom_radius = .16; c.top_radius = 1.0; c.height = 1; c.radial_segments = 28; c.rings = 6; c.cap_top = false; c.cap_bottom = false; var s := _st(); s.append_from(c, 0, Transform3D(Basis.IDENTITY, Vector3.UP * .5)); _kit.cone = s.commit()
	return _kit.cone
## Alinha um facho de `a` até o chão em `b`, com raio `r` embaixo.
static func aim_cone(n: Node3D, a: Vector3, b: Vector3, r: float) -> void: var d := b - a; var y := d.normalized(); var x := y.cross(Vector3.BACK).normalized(); n.global_transform = Transform3D(Basis(x * r, d, x.cross(y) * r), a)

func _put(s: SurfaceTool, mt: Material, par: Node, far := 0.0) -> MeshInstance3D: var q := Mats.mesh(s.commit(), mt, Vector3.ZERO, par); q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.visibility_range_end = far; return q
func _many(me: Mesh, mt: Material, xf: Array, par: Node3D) -> MultiMeshInstance3D: return Mansion.many(me, mt, xf, par)
static func at(x: float, z: float, yaw := 0.0, y := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))
func _sign(t: String, p: Vector3, yaw: float, par: Node, w := 1.9, c := Color(.10, .30, .26)) -> void:
	var s := _st(); var b := Basis(Vector3.UP, yaw); bx(s, Vector3(w, .30, .05), p, Color(c, 1), b); _put(s, stuff(), par, 26)
	for g in [0.0, PI]: var l := Label3D.new(); l.font = load("res://assets/fonts/Rajdhani-Bold.ttf"); l.font_size = 48; l.pixel_size = .0042; l.text = t; l.modulate = Color(.80, .86, .80); l.outline_size = 0; l.shaded = true; l.double_sided = false; l.position = p + b * Basis(Vector3.UP, g) * Vector3(0, 0, .03); l.rotation.y = yaw + g; l.visibility_range_end = 22; par.add_child(l)

# ---- cenário
func _make() -> void:
	rng.seed = 21; plan(); for k in ["A", "B", "M", "L", "O", "R"]: rooms[k] = Node3D.new(); add_child(rooms[k])
	for d in DOORS: portals.append({ a = ch(d[0]), b = ch(d[1]), pos = (mid(d[0]) + mid(d[1])) / 2 })
	_shell(); _bodies(); _lamps(); _wards(); _morgue(); _lab(); _lobby(); _halls(); _theatre(); _panels(); _cull(START)

## Piso, teto e paredes, em pedaços para a luz e o descarte.
func _shell() -> void:
	var F := {}; var W := {}; var R := {}; var Y := Vector3.UP
	for y in MAP.size(): for x in 11:
		var c := Vector2i(x, y); var k := ch(c); if k == ".": continue
		var id := k if k != "#" else "#%d %d" % [x / 4, y / 4]; if k in ["O", "R"]: id = "%s%d" % [k, x / 5]
		if not F.has(id): F[id] = _st(); W[id] = _st(); R[id] = _st(); chunks[id] = k
		var h: float = TOP[k]; var o := mid(c) - Vector3(C / 2, 0, C / 2); Graveyard._quad(F[id], o, Vector3(C, 0, 0), Vector3(0, 0, C), Y); Graveyard._quad(R[id], o + Y * h, Vector3(C, 0, 0), Vector3(0, 0, C), Vector3.DOWN)
		for i in 4:
			var d: Vector2i = DIRS[i]; if ch(c + d) == k: continue
			var n := Vector3(-d.x, 0, -d.y); var u := Vector3(absf(d.y), 0, absf(d.x)); var p := mid(c) - n * (C / 2 - T) - u * C / 2; var e0 := T if ch(c - Vector2i(u.x, u.z)) == k and ch(c - Vector2i(u.x, u.z) + d) == k else 0.0; var e1 := T if ch(c + Vector2i(u.x, u.z)) == k and ch(c + Vector2i(u.x, u.z) + d) == k else 0.0; var w := door(c, c + d)
			if w == 0: Graveyard._quad(W[id], p - u * e0, u * (C + e0 + e1), Y * h, n); continue
			var g := (C - w) / 2; Graveyard._quad(W[id], p - u * e0, u * (g + e0), Y * h, n); Graveyard._quad(W[id], p + u * (g + w), u * (g + e1), Y * h, n); Graveyard._quad(W[id], p + u * g + Y * DH, u * w, Y * (h - DH), n); Graveyard._quad(W[id], p + u * g, -n * T, Y * DH, u); Graveyard._quad(W[id], p + u * (g + w), -n * T, Y * DH, -u); Graveyard._quad(W[id], p + u * g + Y * DH, u * w, -n * T, Vector3.DOWN)
	var P := { "#": [Color(.40, .50, .46), Color(.17, .30, .27)], "A": [Color(.44, .50, .44), Color(.20, .32, .25)], "B": [Color(.48, .48, .42), Color(.34, .20, .16)], "M": [Color(.46, .50, .52), Color(.24, .30, .34)], "L": [Color(.42, .48, .52), Color(.18, .28, .36)], "R": [Color(.50, .48, .40), Color(.30, .22, .15)], "O": [Color(.40, .52, .50), Color(.14, .32, .30)] }
	var G := { "#": [Color(.25, .27, .25), Color(.13, .16, .15)], "A": [Color(.24, .25, .22), Color(.15, .17, .15)], "B": [Color(.25, .24, .20), Color(.17, .14, .12)], "M": [Color(.24, .26, .27), Color(.17, .19, .20)], "L": [Color(.23, .25, .27), Color(.14, .17, .19)], "R": [Color(.28, .26, .21), Color(.14, .11, .085)], "O": [Color(.24, .28, .27), Color(.15, .19, .185)] }; var mats := {}
	for k in P: mats[k] = [Mats.shader("ward", { mode = 1, a = G[k][0], b = G[k][1] }), Mats.shader("ward", { mode = 0, a = P[k][0], b = P[k][1], top = TOP[k] })]
	var roof := Mats.shader("ward", { mode = 2, a = Color(.33, .34, .31) })
	for id in F: var k: String = chunks[id]; var par: Node = rooms[k] if rooms.has(k) else self; for q in [[F[id], mats[k][0]], [W[id], mats[k][1]], [R[id], roof]]: _put(q[0], q[1], par, 46)
	var s := _st(); var red := Color(.34, .05, .04, 1); var gr := Color(.06, .24, .16, 1) # faixas no piso: siga a vermelha
	bx(s, Vector3(.09, .006, 38.4), Vector3(.30, .003, 28.3), red); bx(s, Vector3(.09, .006, 20.0), Vector3(-.30, .003, 31.5), gr); bx(s, Vector3(10.6, .006, .09), Vector3(-5.5, .003, 21.5), gr); _put(s, stuff(), self)
func _bodies() -> void:
	for r: Rect2 in walls: Mats.collider(Vector3(r.size.x, 6, r.size.y), Vector3(r.get_center().x, 3, r.get_center().y), self)
	for r: Rect2 in solids: Mats.collider(Vector3(r.size.x, 1.2, r.size.y), Vector3(r.get_center().x, .6, r.get_center().y), self)
	Mats.collider(Vector3(44, 1, 64), Vector3(0, -.5, 20), self)

## Lâmpadas fluorescentes: um só desenho para todos os tubos, cor por instância.
func _lamps() -> void:
	var L := []; for q in TUBES: L.append([mid(Vector2i(q[0], q[1])), "#", 1 if q[2] else 0, q[0] in [0, 5, 10] and q[1] in [6, 10]])
	for q in [[-11.7, 28.8, "A", 1], [-5.4, 28.8, "A", 0], [11.7, 28.8, "B", 0], [5.4, 28.8, "B", 1], [-11.5, 13.2, "M", 1], [-5.0, 14.4, "M", 0], [11.5, 14.4, "L", 0], [5.2, 14.4, "L", 1], [-3.6, 41.5, "R", 1], [4.0, 45.0, "R", 0]]: L.append([Vector3(q[0], 0, q[1]), q[2], q[3], false])
	var box := _st(); bx(box, Vector3(1.5, .07, .26), Vector3(0, -.035, 0), Color(.42, .44, .42, 1)); var tube := _st(); for z in [-.06, .06]: tb(tube, Vector3(-.68, -.09, z), Vector3(.68, -.09, z), .020, Color.WHITE)
	var xf := []; for i in L.size():
		var q: Array = L[i]; var p: Vector3 = q[0] + Vector3.UP * TOP[q[1]]; var bent := 0.0 if rng.randf() < .7 else rng.randf_range(-.16, .16); xf.append(Transform3D(Basis(Vector3.UP, PI / 2 if q[3] else 0.0) * Basis(Vector3.BACK, bent), p - Vector3.UP * absf(bent) * .5)); var l := Mats.omni(COLD, 0, 6.8, p - Vector3.UP * .55, rooms[q[1]] if rooms.has(q[1]) else self); l.distance_fade_enabled = true; l.distance_fade_begin = 17; l.distance_fade_length = 5; lamps.append({ pos = p, light = l, i = i, zone = q[1], mode = q[2], k = 0.0, seed = rng.randf() * 90, pop = false })
	_many(box.commit(), stuff(), xf, self); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = tube.commit(); mm.instance_count = xf.size(); for i in xf.size(): mm.set_instance_transform(i, xf[i]); mm.set_instance_color(i, Color.BLACK)
	var g := StandardMaterial3D.new(); g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; g.vertex_color_use_as_albedo = true; var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = g; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o); glow_mm = mm

func _wards() -> void:
	for k in ["A", "B"]:
		var g := 1.0 if k == "A" else -1.0; var par: Node3D = rooms[k]; var xb := []; var xs := []; var iv := []; var cu := []
		for i in BEDS.size():
			var b: Array = BEDS[i]; var x := at(b[0] * g, b[1], PI if b[2] else 0.0); xb.append(x); var has := (i * 5 + (0 if k == "A" else 3)) % 8 < 5
			if has: beds.append({ zone = k, i = xs.size(), pos = x.origin, n = Vector3(0, 0, -1 if b[2] else 1), used = false }); xs.append(x)
			if i in [0, 3, 6]: iv.append(at(b[0] * g + .72, b[1] + (.7 if b[2] else -.7)))
		for q in [[-13.6, 24.6], [-11.0, 24.6], [-5.6, 24.6], [-3.1, 24.6], [-13.95, 32.9], [-6.55, 32.9], [-3.9, 32.9]]: cu.append(Transform3D(Basis(Vector3.UP, PI / 2).scaled_local(Vector3(2.0, 1.95, 1)), Vector3(q[0] * g, 1.28, q[1])))
		_many(bed(), stuff(), xb, par); sheets[k] = { lie = _many(shroud(0), stuff(), xs, par), sit = _many(shroud(1), stuff(), xs, par), xf = xs }; sheets[k].sit.visible = false
		var s := _st(); tb(s, Vector3(0, .05, 0), Vector3(0, 1.95, 0), .012, STEEL); for i in 4: var a := TAU * i / 4; tb(s, Vector3(0, .1, 0), Vector3(cos(a) * .26, .03, sin(a) * .26), .012, STEEL, 4)
		tb(s, Vector3(-.15, 1.95, 0), Vector3(.15, 1.95, 0), .008, STEEL, 4); bx(s, Vector3(.13, .22, .05), Vector3(.14, 1.78, 0), Color(.30, .07, .05, 1)); tb(s, Vector3(.14, 1.68, 0), Vector3(.05, .8, .1), .005, Color(.25, .06, .05, 1), 4); _many(s.commit(), stuff(), iv, par)
		var qm := _plane(18, 10); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = qm; mm.instance_count = cu.size(); var v0 := veils.size()
		for i in cu.size(): mm.set_instance_transform(i, cu[i]); mm.set_instance_custom_data(i, Color(0, rng.randf(), 0, 0)); veils.append({ zone = k, mm = mm, i = i, seed = rng.randf(), pos = Vector3(cu[i].origin.x, 0, cu[i].origin.z), n = Vector3(signf(7.2 * g - cu[i].origin.x), 0, 0), s = 0.0, want = 0.0, l = 0.0, used = false }); mm.set_instance_custom_data(i, Color(0, veils[-1].seed, 0, 0))
		var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = Mats.shader("curtain", { color = Color(.34, .47, .42) if k == "A" else Color(.48, .40, .32) }); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.extra_cull_margin = 1; par.add_child(o)
		var r := _st(); for c: Transform3D in cu: tb(r, c.origin + Vector3(0, .99, -1.05), c.origin + Vector3(0, .99, 1.05), .014, STEEL, 5); for z in [-1.0, 1.0]: tb(r, c.origin + Vector3(0, .99, z), c.origin + Vector3(0, TOP[k] - 1.28, z), .008, STEEL, 4)
		_put(r, stuff(), par)
static func _plane(nu: int, nv: int) -> Mesh: # cortina: 1 x 1, UV.y desce
	if _kit.has("veil"): return _kit.veil
	var s := _st(); for j in nv: for i in nu: for o in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]: var u := Vector2(float(i + o[0]) / nu, float(j + o[1]) / nv); s.set_normal(Vector3.BACK); s.set_uv(u); s.add_vertex(Vector3(u.x - .5, .5 - u.y, 0))
	_kit.veil = s.commit(); return _kit.veil

func _morgue() -> void:
	var par: Node3D = rooms.M; var s := _st(); bx(s, Vector3(8.9, .12, .7), Vector3(-10.75, .06, 9.47), Color(.16, .17, .17, .5)); bx(s, Vector3(8.9, .20, .74), Vector3(-10.75, 2.42, 9.49), Color(.16, .17, .17, .5)); bx(s, Vector3(8.8, 2.3, .5), Vector3(-10.75, 1.25, 9.38), Color(.03, .03, .032, .5)); var xf := []
	for i in 10: for j in 3: var p := Vector3(-14.72 + i * .882, .48 + j * .745, 9.70); xf.append(Transform3D(Basis.IDENTITY, p)); doors.append({ i = xf.size() - 1, pos = p, n = Vector3(0, 0, 1), used = false, low = j })
	var mm := _many(drawer(), stuff(), xf, par).multimesh; for d in doors: d.mm = mm
	for p in [Vector3(-12.0, 0, 15.7), Vector3(-7.6, 0, 15.7)]: # mesas de autópsia
		bx(s, Vector3(.34, .8, .5), p + Vector3(0, .4, 0), Color(.30, .32, .32, .5)); bx(s, Vector3(.86, .05, 2.1), p + Vector3(0, .84, 0), STEEL); for x in [-.42, .42]: bx(s, Vector3(.03, .09, 2.1), p + Vector3(x, .88, 0), STEEL)
		for z in [-1.04, 1.04]: bx(s, Vector3(.86, .09, .03), p + Vector3(0, .88, z), STEEL)
		bx(s, Vector3(.10, .006, 1.4), p + Vector3(.04, .868, .1), Color(.14, .012, .010, 1)); tb(s, p + Vector3(.3, .86, -.95), p + Vector3(.3, 1.3, -.95), .016, STEEL); tb(s, p + Vector3(.3, 1.3, -.95), p + Vector3(.06, 1.25, -.8), .013, STEEL)
	bx(s, Vector3(.5, .9, 1.6), Vector3(-2.3, .45, 17.6), Color(.36, .38, .38, .5)); bx(s, Vector3(.06, .006, 1.2), Vector3(-9.8, .004, 15.9), Color(.05, .05, .05, .5)); _put(s, stuff(), par)
	var x := at(-7.6, 15.7); x.origin.y = .20; var b := _many(shroud(0), stuff(), [x], par); sheets.M = { lie = b, sit = _many(shroud(1), stuff(), [x], par), xf = [x] }; sheets.M.sit.visible = false; beds.append({ zone = "M", i = 0, pos = Vector3(-7.6, 0, 15.7), n = Vector3(1, 0, 0), used = false })

func _lab() -> void:
	var par: Node3D = rooms.L; xray = Mats.shader("xray"); var q := Mats.mesh(Mats.quad(), xray, Vector3(8.4, 1.85, 9.17), par); q.scale = Vector3(3.1, .74, 1); q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var l := Mats.omni(Color(.6, .85, 1.0), 2.2, 6, Vector3(8.4, 1.8, 10.1), par); l.distance_fade_enabled = true; l.distance_fade_begin = 15; l.distance_fade_length = 4
	var s := _st(); bx(s, Vector3(6.4, 1.6, .05), Vector3(8.4, 1.85, 9.14), Color(.14, .15, .15, 1)); bx(s, Vector3(.9, .7, 2.2), Vector3(8.45, .35, 14.45), Color(.20, .22, .22, 1)); bx(s, Vector3(1.0, .08, 2.3), Vector3(8.45, .76, 14.45), Color(.08, .09, .09, 1)) # mesa de raio X
	tb(s, Vector3(7.5, 0, 15.3), Vector3(7.5, 2.6, 15.3), .05, STEEL, 8); tb(s, Vector3(7.5, 2.3, 15.3), Vector3(8.45, 2.3, 14.9), .045, STEEL, 8); bx(s, Vector3(.42, .38, .5), Vector3(8.45, 2.15, 14.8), Color(.40, .42, .40, 1)); tb(s, Vector3(8.45, 1.98, 14.8), Vector3(8.45, 1.80, 14.8), .10, Color(.06, .06, .06, .5), 10)
	for o in [[4.8, 3.5], [13.5, 4.5]]: # estantes de frascos
		for y in [.45, .95, 1.45, 1.95]: bx(s, Vector3(o[1], .03, .42), Vector3(o[0], y, 19.42), Color(.34, .36, .34, 1))
		for g in [-1, 1]: bx(s, Vector3(.04, 2.0, .42), Vector3(o[0] + o[1] / 2 * g, 1.0, 19.42), Color(.34, .36, .34, 1))
		for y in [.465, .965, 1.465]: for i in int(o[1] / .27): if rng.randf() < .72: var h := rng.randf_range(.14, .30); var c: Color = [Color(.26, .30, .12, 1), Color(.32, .20, .08, 1), Color(.22, .28, .26, 1), Color(.30, .08, .05, 1)].pick_random(); var x: float = o[0] - o[1] / 2 + .2 + i * .27; tb(s, Vector3(x, y, 19.4), Vector3(x, y + h, 19.4), .075, c, 8); tb(s, Vector3(x, y + h, 19.4), Vector3(x, y + h + .03, 19.4), .066, Color(.05, .05, .05, .5), 8)
	bx(s, Vector3(.45, 1.9, 1.6), Vector3(15.85, .95, 12.0), Color(.50, .52, .48, 1)); bx(s, Vector3(.02, 1.5, 1.4), Vector3(15.61, 1.05, 12.0), Color(.10, .13, .13, .5)); for w in [[.05, .22], [.22, .05]]: bx(s, Vector3(.012, w[0], w[1]), Vector3(15.60, 1.45, 12.0), Color(.55, .04, .04, 1))
	_put(s, stuff(), par); m.add_inter(global_position + MEDS - Vector3(.9, 0, 0), 2.0, "PEGAR REMÉDIOS", _heal, .7)
func _heal() -> void: m.player.heal(50); m.player.add_corruption(-12); Sfx.play("glass", .7, 1.2); Sfx.play("pickup", 1, .8); m.hud.toast("Ainda havia remédio. Vida recuperada.", COLD, 3)

func _lobby() -> void:
	var par: Node3D = rooms.R; var s := _st(); var wd := Color(.20, .13, .085, 1); bx(s, Vector3(3.9, 1.0, .10), Vector3(-5.65, .5, 42.85), wd); bx(s, Vector3(4.1, .06, .7), Vector3(-5.65, 1.03, 42.6), Color(.34, .33, .29, 1)); bx(s, Vector3(.10, 1.0, .9), Vector3(-3.75, .5, 42.4), wd); bx(s, Vector3(.34, .30, .32), Vector3(-5.0, 1.21, 42.4), Color(.30, .29, .24, 1)); bx(s, Vector3(.26, .20, .02), Vector3(-5.0, 1.23, 42.57), Color(.012, .02, .018, .5)); bx(s, Vector3(.20, .07, .16), Vector3(-6.4, 1.09, 42.6), Color(.03, .03, .03, 1))
	for i in 3: bx(s, Vector3(.5, 1.5, .62), Vector3(-8.4, .75, 46.0 + i * .7), Color(.26, .30, .27, 1)); for y in [.3, .7, 1.1]: bx(s, Vector3(.02, .03, .2), Vector3(-8.13, y, 46.0 + i * .7), Color(.05, .05, .05, .5))
	for z in [40.75, 43.55]: bench(s, Vector3(5.7, 0, z), 0.0)
	bx(s, Vector3(3.0, 2.5, .08), Vector3(0, 1.25, 48.44), Color(.13, .18, .17, 1)); bx(s, Vector3(.05, 2.5, .10), Vector3(0, 1.25, 48.42), Color(.02, .02, .02, 1)); for x in [-.72, .72]: bx(s, Vector3(.95, .85, .02), Vector3(x, 1.65, 48.39), Color(.02, .035, .045, .5))
	for i in 5: tb(s, Vector3(-.5, 1.02 + .05 * (i % 2), 48.34), Vector3(.5, 1.05 - .04 * i, 48.34), .018, Color(.16, .13, .11, .5), 5) # corrente na saída
	_put(s, stuff(), par); _sign("RECEPÇÃO", Vector3(-5.65, 2.75, 42.3), 0, par, 1.5); for z in [41.4, 45.2]: for g in [-1, 1]: _window(par, Vector3((9 - T - .01) * g, 1.9, z), -PI / 2 * g)
	var c := _st(); tb(c, Vector3(0, 2.75, 37.95), Vector3(0, 2.75, 38.0), .22, Color(.50, .49, .44, 1), 20); bx(c, Vector3(.02, .17, .01), Vector3(.0, 2.82, 38.01), Color(.02, .02, .02, 1)); bx(c, Vector3(.13, .02, .01), Vector3(-.06, 2.75, 38.01), Color(.02, .02, .02, 1)); _put(c, stuff(), par)
static func bench(s: SurfaceTool, p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw); tb(s, p + b * Vector3(-1.5, .38, 0), p + b * Vector3(1.5, .38, 0), .025, STEEL); for x in [-1.3, 1.3]: tb(s, p + b * Vector3(x, .38, 0), p + b * Vector3(x, .02, .2), .02, STEEL, 4); tb(s, p + b * Vector3(x, .38, 0), p + b * Vector3(x, .02, -.2), .02, STEEL, 4)
	for i in 5: if i != 3: var x := -1.2 + i * .6; bx(s, Vector3(.48, .04, .44), p + b * Vector3(x, .43, .02), Color(.42, .22, .08, 1), b * Basis(Vector3.RIGHT, -.06)); bx(s, Vector3(.48, .42, .04), p + b * Vector3(x, .68, -.22), Color(.42, .22, .08, 1), b * Basis(Vector3.RIGHT, -.16))
func _window(par: Node3D, p: Vector3, yaw: float) -> void:
	var w := Node3D.new(); w.position = p; w.rotation.y = yaw; par.add_child(w); var q := QuadMesh.new(); q.size = Vector2(1.5, 1.7); Mats.mesh(q, Mats.shader("picture", { mode = 1, seed = rng.randf() * 9, size = q.size }), Vector3(0, .1, .015), w).visibility_range_end = 30
	var f := Mats.mesh(Mats.plane(), Mats.shader("gloom", { mode = 0 }), Vector3(0, .018 - p.y, 1.9), w); f.scale = Vector3(.8, 1, 1.3); f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; f.visibility_range_end = 20

func _halls() -> void:
	_many(gurney(), stuff(), [at(-6.95, 37.1, PI / 2), at(11.65, 20.5, PI / 2), at(-17.35, 32.25)], self); var xs := Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-6.95, .24, 37.1)); var b := _many(shroud(0), stuff(), [xs], self); sheets["#"] = { lie = b, sit = _many(shroud(1), stuff(), [xs], self), xf = [xs] }; sheets["#"].sit.visible = false; beds.append({ zone = "#", i = 0, pos = Vector3(-6.95, 0, 37.1), n = Vector3(0, 0, -1), used = false })
	var s := _st(); bench(s, Vector3(17.45, 0, 25.35), -PI / 2); for g in [-1, 1]: for z in [23.0, 34.0]: bx(s, Vector3(.10, .9, .14), Vector3(17.8 * g, .9, z), Color(.40, .06, .04, 1)) # extintores
	for q in [[3.0, 34.6, .4], [-9.0, 22.6, 1.2], [14.5, 35.0, 2.0], [-16.6, 27.0, .8], [1.0, 24.5, 2.6], [6.0, 21.0, .2]]: for i in 5: bx(s, Vector3(.21, .004, .297), Vector3(q[0] + rng.randf_range(-.8, .8), .004 + i * .001, q[1] + rng.randf_range(-.7, .7)), Color(.42, .40, .33, 0), Basis(Vector3.UP, rng.randf() * TAU))
	_put(s, stuff(), self); for g in [-1, 1]: for z in [25.4, 32.2]: _window(self, Vector3((19.8 - T - .01) * g, 1.75, z), -PI / 2 * g)
	_sign("CENTRO CIRÚRGICO", Vector3(0, 2.72, 33.9), 0, self, 2.1, Color(.36, .05, .04)); _sign("ENFERMARIA 1", Vector3(-10.8, 2.72, 34.45), 0, self, 1.7); _sign("ENFERMARIA 2", Vector3(10.8, 2.72, 34.45), 0, self, 1.7); _sign("NECROTÉRIO", Vector3(-10.8, 2.72, 20.05), 0, self, 1.7); _sign("RAIO X", Vector3(10.8, 2.72, 20.05), 0, self, 1.3)
	var lf := _st(); bx(lf, Vector3(.80, 2.28, .045), Vector3(.40, 1.15, 0), Color(.30, .38, .34, 1)); for g in [-1, 1]: tb(lf, Vector3(.42, 1.62, .012 * g), Vector3(.42, 1.62, .030 * g), .15, Color(.05, .07, .07, .5), 12); bx(lf, Vector3(.10, .32, .012), Vector3(.70, 1.05, .03 * g), STEEL)
	var xl := []; for d in DOORS: if d[2] < 2: # folhas abertas para dentro do cômodo
		var o := (mid(d[0]) + mid(d[1])) / 2; var n := (mid(d[0]) - o).normalized(); var u := Vector3(n.z, 0, -n.x); for g in [-1.0, 1.0]: var hg: Vector3 = o + u * .85 * g + n * .10; var dr: Vector3 = (n * 1.0 + u * .22 * g).normalized(); xl.append(Transform3D(Basis(dr, Vector3.UP, dr.cross(Vector3.UP)), hg))
	_many(lf.commit(), stuff(), xl, self)
	chair = Node3D.new(); add_child(chair); chair.position = Vector3(2.9, 0, 38.6); chair.rotation.y = .5; var w := _st(); for x in [-.30, .30]: # cadeira de rodas
		wheel(w, Vector3(x, .31, -.10), .30, Color(.10, .10, .10, .5)); wheel(w, Vector3(x * .85, .10, .34), .09, Color(.06, .06, .06, .5)); tb(w, Vector3(x * .8, .48, -.22), Vector3(x * .8, 1.02, -.32), .014, STEEL); tb(w, Vector3(x * .8, 1.02, -.32), Vector3(x * .8, 1.0, -.46), .016, Color(.04, .04, .04, 1)); tb(w, Vector3(x * .8, .70, -.24), Vector3(x * .8, .70, .2), .014, STEEL); tb(w, Vector3(x * .8, .70, .2), Vector3(x * .8, .12, .42), .013, STEEL); bx(w, Vector3(.16, .02, .16), Vector3(x * .5, .12, .48), STEEL)
	bx(w, Vector3(.48, .04, .44), Vector3(0, .49, .0), Color(.10, .07, .05, 1)); bx(w, Vector3(.48, .44, .03), Vector3(0, .78, -.27), Color(.10, .07, .05, 1), Basis(Vector3.RIGHT, -.16)); _put(w, stuff(), chair, 30)
	gate = Mats.collider(Vector3(2.7, 4, .3), Vector3(0, 2, GATE), self); for g in [-1, 1]: # porta dupla da cirurgia
		var h := Node3D.new(); h.position = Vector3(1.3 * g, 0, GATE); add_child(h); var s2 := _st(); bx(s2, Vector3(1.28, 2.32, .06), Vector3(-.65 * g, 1.16, 0), Color(.24, .36, .33, 1)); bx(s2, Vector3(1.28, .34, .07), Vector3(-.65 * g, .5, 0), STEEL); for f in [-1, 1]: tb(s2, Vector3(-.72 * g, 1.6, .02 * f), Vector3(-.72 * g, 1.6, .042 * f), .19, Color(.10, .05, .04, .5), 16); tb(s2, Vector3(-1.15 * g, .9, .06 * f), Vector3(-1.15 * g, 1.3, .06 * f), .016, STEEL)
		_put(s2, stuff(), h, 40); leaves.append({ node = h, g = g })
	gate_lamp = Mats.box(Vector3(1.3, .26, .10), Mats.glow(Color(1, .10, .06), 1.8), Vector3(0, 2.62, GATE + .18), self); _sign("CIRURGIA", Vector3(0, 2.62, GATE + .24), 0, self, 1.1, Color(.28, .02, .02)); var l := Mats.omni(Color(1, .16, .10), 1.6, 5, Vector3(0, 2.4, GATE + 1.0), self); l.distance_fade_enabled = true; l.distance_fade_begin = 16; l.distance_fade_length = 4; gate_lamp.set_meta("light", l)

func _theatre() -> void:
	var par: Node3D = rooms.O; var s := _st(); bx(s, Vector3(.5, .7, .8), Vector3(0, .35, -7.35), Color(.30, .32, .32, .5)); bx(s, Vector3(.62, .10, 1.9), Vector3(0, .88, -7.35), Color(.06, .08, .08, 1), Basis(Vector3.UP, PI / 2)); bx(s, Vector3(.5, .12, .34), Vector3(-.95, .94, -7.35), Color(.06, .08, .08, 1)); bx(s, Vector3(.9, .004, .36), Vector3(.1, .935, -7.3), Color(.16, .012, .010, 1)) # mesa de operação
	for x in [-.28, .30]: bx(s, Vector3(.07, .03, .66), Vector3(x, .95, -7.35), Color(.22, .13, .07, 1)) # correias
	bx(s, Vector3(1.0, .05, .6), Vector3(-3.3, .92, -7.9), STEEL); for x in [-3.75, -2.85]: for z in [-8.15, -7.65]: tb(s, Vector3(x, 0, z), Vector3(x, .92, z), .015, STEEL, 4)
	for i in 9: bx(s, Vector3(.025, .012, rng.randf_range(.16, .34)), Vector3(-3.7 + i * .1, .955, -7.9), Color(.55, .57, .6, .5), Basis(Vector3.UP, rng.randf_range(-.12, .12)))
	bx(s, Vector3(.62, 1.45, .55), Vector3(3.0, .72, -7.9), Color(.36, .42, .40, 1)); for y in [1.0, 1.25]: bx(s, Vector3(.42, .18, .02), Vector3(3.0, y, -7.61), Color(.02, .05, .04, .5)); for x in [3.45, 3.68]: tb(s, Vector3(x, 0, -7.9), Vector3(x, 1.25, -7.9), .11, Color(.10, .26, .16, 1) if x < 3.5 else Color(.30, .30, .32, 1), 10)
	for g in [-1, 1]: bx(s, Vector3(.5, 2.0, 3.0), Vector3(12.0 * g, 1.0, -3.4), Color(.40, .44, .42, 1)); for i in 3: bx(s, Vector3(.02, 1.5, .85), Vector3(11.74 * g, 1.1, -4.4 + i * 1.0), Color(.06, .09, .09, .5))
	for i in 16: var a := rng.randf() * TAU; var r := rng.randf_range(2.0, 8.0); bx(s, Vector3(rng.randf_range(.1, .5), .004, rng.randf_range(.05, .25)), Vector3(cos(a) * r, .003, sin(a) * r * .9), Color(.10, .010, .008, 1), Basis(Vector3.UP, rng.randf() * TAU))
	bx(s, Vector3(16.6, .14, .25), Vector3(0, 3.0, -8.80), STEEL); bx(s, Vector3(16.6, .14, .25), Vector3(0, 4.85, -8.80), STEEL); _put(s, stuff(), par)
	gallery = Mats.shader("curtain", { glass = true, color = Color(.07, .11, .10), power = .8 }); var q := Mats.mesh(Mats.quad(), gallery, Vector3(0, 3.93, -8.86), par); q.scale = Vector3(8.2, .87, 1); q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # a plateia
	for g in [-1, 1]: for z in [-5.0, 5.0]: var l := Mats.omni(COLD, 1.3, 9, Vector3(9.0 * g, 3.6, z), par); l.distance_fade_enabled = true; l.distance_fade_begin = 22; l.distance_fade_length = 5
	head = Node3D.new(); head.position = Vector3(0, 4.5, 0); par.add_child(head); head.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; var h := _st(); tb(h, Vector3(0, -.02, 0), Vector3(0, .16, 0), .72, Color(.44, .46, .44, 1), 24); tb(h, Vector3(0, .16, 0), Vector3(0, .34, 0), .16, STEEL, 10); var dk := Color(.44, .46, .44, 1); h.set_color(dk); h.set_normal(Vector3.UP); for i in 24: for p in [-1, i, i + 1]: h.add_vertex(Vector3(0, .17, 0) if p < 0 else Vector3(cos(TAU * p / 24) * .72, .16, sin(TAU * p / 24) * .72))
	_put(h, stuff(), head); var g2 := _st(); for i in 7: var a := TAU * i / 6; var c := Vector3(cos(a), 0, sin(a)) * (.44 if i < 6 else 0.0); tb(g2, c + Vector3(0, -.05, 0), c, .16, Color.WHITE, 14); g2.set_normal(Vector3.DOWN); for k in 14: for p in [Vector3.ZERO, Vector3(cos(TAU * (k + 1) / 14), 0, sin(TAU * (k + 1) / 14)), Vector3(cos(TAU * k / 14), 0, sin(TAU * k / 14))]: g2.add_vertex(c + Vector3(0, -.05, 0) + p * .16)
	var gm := Mats.glow(SPOT, 2.2); gm.cull_mode = BaseMaterial3D.CULL_DISABLED; _put(g2, gm, head); var ar := _st(); tb(ar, Vector3(0, 4.85, 0), Vector3(0, 5.8, 0), .05, STEEL, 8); _put(ar, stuff(), par)
	beam = Mats.mesh(cone(), Mats.shader("beam", { color = SPOT, power = .5 }), Vector3.ZERO, par); beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pool = Mats.mesh(Mats.plane(), Mats.shader("ring", { mode = 5, color = SPOT, prog = 1.0, power = .5 }), Vector3(0, .03, 0), par); pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; spot_l = Mats.omni(SPOT, 3, 9, Vector3(0, 2.6, 0), par); for x in [beam, pool, spot_l]: x.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func _panels() -> void:
	for i in 3:
		var q: Array = PANELS[i]; var p: Vector3 = q[0]; var n: Vector3 = q[1]; var par: Node3D = rooms[q[2]]; var b := Node3D.new(); b.position = p; b.rotation.y = atan2(n.x, n.z); par.add_child(b); var s := _st(); bx(s, Vector3(.80, 1.05, .16), Vector3(0, 1.45, .08), Color(.30, .33, .31, 1)); bx(s, Vector3(.70, .95, .02), Vector3(0, 1.45, .17), Color(.05, .055, .055, .5)); for x in 4: for y in 2: bx(s, Vector3(.09, .18, .05), Vector3(-.24 + x * .16, 1.26 + y * .28, .19), Color(.02, .02, .02, 1))
		for x in [-.25, .25]: tb(s, Vector3(x, 1.97, .08), Vector3(x, TOP[q[2]], .08), .028, STEEL)
		bx(s, Vector3(.7, .10, .015), Vector3(0, 1.88, .17), Color(.55, .42, .04, 1)); _put(s, stuff(), b); var lv := Node3D.new(); lv.position = Vector3(.52, 1.45, .10); b.add_child(lv); var h := _st(); bx(h, Vector3(.05, .40, .05), Vector3(0, -.16, .08), Color(.45, .05, .03, 1)); bx(h, Vector3(.10, .12, .10), Vector3(0, 0, .04), STEEL); _put(h, stuff(), lv); lv.rotation.x = 0.0
		var bulb := Mats.sphere(.055, Mats.glow(Color(1, .12, .06), 2.4), Vector3(0, 2.05, .16), b); var l := Mats.omni(Color(1, .2, .12), 1.5, 4.5, Vector3(0, 2.0, .7), b); var g := Mats.mesh(Mats.plane(), Mats.shader("ring", { mode = 5, color = COLD, prog = 1.0, power = .4 }), Vector3(0, .05, 1.1), b); g.scale = Vector3(1.3, 1, 1.3); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		panels.append({ node = b, zone = q[2], lever = lv, bulb = bulb, light = l, ring = g, on = false, won = false, pos = p }); m.add_inter(global_position + p + n * 1.1, 2.0, "LIGAR ENERGIA", _power.bind(i), 1.1, b)

# ---- travessia
func _cull(p: Vector3) -> void:
	var k := ch(cell(p))
	for r in rooms:
		var v: bool = r == k; if not v: for q in portals: if (q.a == r or q.b == r) and q.pos.distance_to(p) < (20.0 if r == "R" or opened and r == "O" else 10.5 if r != "O" else 0.0): v = true; break
		rooms[r].visible = v
func tick(dt: float) -> void:
	if m.player.dead: return
	var p := here(); _cull(p); _tubes(dt); _spot(dt); _veils(dt, p); _gas(dt, p)
	odd -= dt; if odd <= 0: odd = randf_range(6, 12); _noise(p)
	if busy or woke: _herd(dt)
	if busy: if alive <= 0: busy = false; m.fighting = false; Sfx.music("loop_hospital", .0); Sfx.play("reward", .5, .8); nurse_t = maxf(nurse_t, 7); var cb := done; done = Callable(); if cb.is_valid(): cb.call()
	if busy: m._goal(); return
	if woke: return
	var c := cell(p); if ch(c) == "#" and not seen.has(c): seen[c] = true; steps += 1
	_walker(dt); _ride(dt, p)
	if ambush < AMBUSH.size() and steps >= AMBUSH[ambush] and ch(c) == "#" and not is_instance_valid(nurse): var r: Array = m.roster; ambush += 1; rouse([[r[1], "minion"], [r[3], r[0]]][ambush - 1], Callable())
	elif opened and ch(c) == "O" and p.z < 6.4: _wake()

func blackout(t: float) -> void: black = maxf(black, t); Sfx.play("tube", .8, .7)
func _tubes(dt: float) -> void:
	black = maxf(0, black - dt); var tm := m.time; m.we.environment.ambient_light_energy = lerpf(m.we.environment.ambient_light_energy, .55 if black > 0 else 1.75 + .18 * lit, minf(1, dt * (14 if black > 0 else 5)))
	for l in lamps:
		var w := 0.0; if black <= 0 and not l.pop:
			if l.mode == 1: var sl := sin(tm * .63 + l.seed * 3.0); w = .62 * (1.0 if sl < .45 else float(fmod(sin(floor(tm * 11.0) * 12.9 + l.seed) * 437.5, 1.0) > -.2)) * (.94 + .06 * sin(tm * 31 + l.seed))
			elif l.mode == 2: w = 1.0 if sin(tm * .31 + l.seed) < .965 else .35
		l.k = move_toward(l.k, w, dt * (9.0 if w > l.k else 16.0)); var e: float = 2.5 * l.k; if absf(l.light.light_energy - e) > .01: l.light.light_energy = e; l.light.visible = l.k > .02; var g: float = l.k * 1.7 + .03; glow_mm.set_instance_color(l.i, Color(g * .86, g, g * .92))
func power_up(z: String) -> void: for l in lamps: if l.zone == z or z == "#" and l.zone == "#": if l.mode < 2 and (z != "#" or rng.randf() < .5): l.mode = 2; Fx.flash(global_position + l.pos - Vector3.UP * .4, COLD, 2, 4, .3)

func _spot(dt: float) -> void:
	if not rooms.O.visible: return
	head.look_at(global_position + spot + Vector3(.001, 0, .001), Vector3.FORWARD); head.rotate_object_local(Vector3.RIGHT, PI / 2); var r := 1.9; aim_cone(beam, head.global_position - head.global_basis.y * .1, global_position + spot + Vector3.UP * .03, r); pool.position = spot + Vector3.UP * .03; pool.scale = Vector3(r, 1, r); spot_l.position = spot + Vector3.UP * 2.2; var k := spot_k * (1 + .05 * sin(m.time * 37)) * (0.0 if black > 0 and not woke else 1.0)
	beam.material_override.set_shader_parameter("power", k * .30); pool.material_override.set_shader_parameter("power", k * .5); spot_l.light_energy = 2.1 * k

## Silhuetas atrás das cortinas: somem quando você chega perto.
func _veils(dt: float, p: Vector3) -> void:
	for v in veils:
		if not rooms[v.zone].visible: continue
		var d: float = v.pos.distance_to(p); if v.want > 0 and d < 2.6 and not v.used: v.want = 0.0; Sfx.at("cloth", global_position + v.pos, .7); Sfx.at("whisper", global_position + v.pos, .7)
		var tl: float = .10 + .06 * sin(m.time * 1.3 + v.seed * 9) + .75 * v.want; if black > 0: tl = .0 if v.want == 0 else .9
		if absf(v.s - v.want) > .005 or absf(v.l - tl) > .01: v.s = move_toward(v.s, v.want, dt * 1.6); v.l = lerpf(v.l, tl, minf(1, dt * 6)); v.mm.set_instance_custom_data(v.i, Color(v.s, v.seed, v.l, 0))

func _noise(p: Vector3) -> void:
	var at := global_position + p + Vector3(randf_range(-8, 8), 1, randf_range(-9, 9)); Sfx.at(["beep", "whisper", "knock", "cry", "step", "wheels", "drawer", "tube"].pick_random(), at, .8, randf_range(.75, 1.0)); if busy or woke or Game.opt.scares == 0: return
	var k := ch(cell(p)); var l: Array = veils.filter(func(v): return not v.used and v.want == 0 and v.zone == k and v.pos.distance_to(p) > 3.5); if l: l.pick_random().want = 1.0
	if k == "L": xray.set_shader_parameter("wrong", 1.0); m.later(5, func(): xray.set_shader_parameter("wrong", 0.0))
	if k == "M" and randf() < .6: _slide(doors.filter(func(d): return not d.used).pick_random(), .35, true)
func _slide(d: Dictionary, k: float, back := false) -> Tween:
	var o: Vector3 = d.pos; var mm: MultiMesh = d.mm; Sfx.at("drawer", global_position + o, .8, 1.1); var w := create_tween(); w.tween_method(func(v: float): mm.set_instance_transform(d.i, Transform3D(Basis.IDENTITY, o + d.n * v)), 0.0, k, .5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT); if back: w.tween_interval(1.2); w.tween_method(func(v: float): if not d.used: mm.set_instance_transform(d.i, Transform3D(Basis.IDENTITY, o + d.n * v)), k, 0.0, .18)
	return w

## A cadeira de rodas anda sozinha, para e vira para você.
func _ride(dt: float, p: Vector3) -> void:
	chair_t -= dt; if chair_t > 0 or Game.opt.scares == 0 or is_instance_valid(nurse): return
	chair_t = randf_range(20, 34); var fw := -m.player.cam.global_basis.z; fw.y = 0; fw = fw.normalized(); var best := Vector3.INF
	for c in MAP.size() * 11:
		var q := Vector2i(c % 11, c / 11); if ch(q) != "#": continue
		var v := mid(q) - p; var L := v.length(); if L > 6 and L < 12 and fw.dot(v / L) > .8 and m.player.clear_line(m.player.global_position + Vector3.UP, global_position + mid(q) + Vector3.UP): best = mid(q); break
	if best == Vector3.INF: return
	var to := (p - best).normalized(); var s := best + fw * 2.2; if not m.player.clear_line(global_position + best + Vector3.UP * .5, global_position + s + Vector3.UP * .5): s = best
	chair.position = s; chair.rotation.y = atan2(-to.x, -to.z); Sfx.at("wheels", global_position + s, 1.5, .9); var w := chair.create_tween(); w.tween_property(chair, "position", best + to * 2.0, 2.1).set_trans(Tween.TRANS_SINE); w.tween_interval(.4); w.tween_property(chair, "rotation:y", atan2(to.x, to.z), .9); w.tween_callback(func(): Sfx.at("laugh", chair.global_position, .8, .7))

# ---- a Enfermeira: no claro é uma estátua; no escuro, ou pelas costas, ela anda
const N_BACK := { chest = Vector3(6, 0, 0), head = Vector3(16, 0, -12), "arm.l" = Vector3(0, 0, 5), "arm.r" = Vector3(0, 0, -5) }
const N_TURN := { chest = Vector3(2, 24, -6), head = Vector3(-4, 50, -28), "arm.l" = Vector3(-8, 0, 8), "arm.r" = Vector3(-20, 0, -8), "fore.r" = Vector3(-60, 0, 0) }
const N_WALK := { chest = Vector3(10, -8, 4), head = Vector3(-10, 0, 22), jaw = Vector3(10, 0, 0), "arm.l" = Vector3(-46, 0, 10), "fore.l" = Vector3(-20, 0, 0), "arm.r" = Vector3(-70, 0, -8), "fore.r" = Vector3(-54, 0, 0), "leg.l" = Vector3(-22, 0, 0), "leg.r" = Vector3(12, 0, 0) }
const N_GRAB := { chest = Vector3(16, 0, 0), head = Vector3(-18, 0, -20), jaw = Vector3(28, 0, 0), "arm.l" = Vector3(-88, 0, 12), "fore.l" = Vector3(-12, 0, 0), "hand.l" = Vector3(-30, 0, 0), "arm.r" = Vector3(-150, 0, -14), "fore.r" = Vector3(-40, 0, 0) }
static func nurse_model() -> SpectreModel: return SpectreModel.make("enfermeira", { rim_col = COLD, rim = .5, gain = .9, fade_h = .25 })
func _walker(dt: float) -> void:
	if m.switching or m.player.locked: return
	var p := here(); var pg := m.player.global_position
	if not is_instance_valid(nurse):
		nurse_t -= dt; if nurse_t > 0 or ch(cell(p)) != "#" or m.scares.busy: return
		var fw := -m.player.cam.global_basis.z; fw.y = 0; fw = fw.normalized(); var o := []
		for y in MAP.size(): for x in 11: var c := Vector2i(x, y); if ch(c) == "#": var v := mid(c) - p; var L := v.length(); if L > 8 and L < 15 and m.player.clear_line(pg + Vector3.UP * 1.4, global_position + mid(c) + Vector3.UP * 1.4): o.append([fw.dot(v / L), c])
		if o.is_empty(): nurse_t = 2; return
		o.sort_custom(func(a, b): return a[0] > b[0]); blackout(.7); nurse = nurse_model(); add_child(nurse); nurse.position = mid(o[0][1]); nurse.rotation.y = atan2(nurse.position.x - p.x, nurse.position.z - p.z); nurse.set_pose(N_BACK, 300); nurse_lit = 0; nurse_age = 0; nurse_beat = 2.4; Sfx.duck(1.5); m.later(.7, func(): Sfx.play("heart", .8)); return
	nurse_age += dt; nurse_beat -= dt; var d := p - nurse.position; d.y = 0; var L := d.length(); var to := -d / maxf(L, .01); var fw := -m.player.cam.global_basis.z; fw.y = 0; fw = fw.normalized(); var clear := m.player.clear_line(pg + Vector3.UP * 1.5, nurse.global_position + Vector3.UP * 1.5); var watched := fw.dot(to) > .70 and clear
	if nurse_beat <= 0: nurse_beat = clampf(L * .22, .9, 2.2); blackout(.55); var was := nurse.position; m.later(.28, func(): if is_instance_valid(nurse) and nurse.position.distance_to(was) < .5: _creep(2.1 + .25 * lit)); Sfx.play("heart", clampf(1.3 - L * .08, .4, 1.1))
	elif not watched and nurse_age > 1.0: _creep(dt * 2.3)
	nurse.mat.set_shader_parameter("gain", .9 if L > 5 else 1.0); if L < 7: m.hud.warn_from(nurse)
	nurse_lit = maxf(0, nurse_lit + (dt if watched and L < 6.5 and fw.dot(to) > .90 else -dt * .4)); nurse.mat.set_shader_parameter("alpha", 1 - .65 * clampf(nurse_lit / 1.3, 0, 1)); nurse.twitch = nurse_lit * .4
	if nurse_lit > 1.3:
		Sfx.at("scream", nurse.global_position, 1, .9); Fx.spark(nurse.global_position + Vector3.UP * 1.5, COLD, 1.6, .8); Soulfx.smoke(m, nurse.global_position + Vector3.UP, Color(.30, .36, .34), .7, 5, 1.1); m.gain(0, 4, nurse.global_position + Vector3.UP * 2); if not m.tips.has("nurse"): m.tips.nurse = true; m.hud.toast("A lanterna de perto a desfaz. Ela vai voltar.", COLD, 4)
		_dismiss()
	elif L < 1.45:
		nurse.set_pose(N_GRAB, 400); nurse.rotation.y = atan2(d.x, d.z); Sfx.play("scream", 1.1, 1.05); Sfx.play("sting", 1); m.hud_glitch(.6); Fx.kick(.9); m.player.hurt(15.0 * Game.threat_dmg(), d.normalized()); m.player.add_corruption(10); m.player.velocity *= .2; blackout(.6)
		if not m.tips.has("nurse2"): m.tips.nurse2 = true; m.hud.toast("Ela só anda no escuro. Vire-se e encare-a de perto com a lanterna.", COLD, 5)
		_dismiss()
	elif nurse_age > 40 or L > 24: _dismiss()
func _creep(k: float) -> void:
	var a := nurse.position; var b := path(global_position + a, m.player.global_position) - global_position; var left := k
	for i in 4:
		var v := b - a; v.y = 0; var L := minf(v.length(), left); if v.length() > .01: a += v.normalized() * L
		left -= L; if left <= .01 or a.distance_to(here()) < 1.3: break
		b = path(global_position + a, m.player.global_position) - global_position
	nurse.position = Vector3(a.x, 0, a.z); var d := here() - a; nurse.rotation.y = atan2(d.x, d.z)
	if k > .5: nurse.set_pose(N_GRAB if d.length() < 3.6 else [N_TURN, N_WALK].pick_random(), 500); Sfx.at("step", nurse.global_position, 1.3, .7)
func _dismiss() -> void:
	if not is_instance_valid(nurse): return
	var s := nurse; nurse = null; nurse_t = randf_range(17, 27) - 2 * lit; var w := s.create_tween(); w.tween_method(func(v: float): s.mat.set_shader_parameter("dissolve", v), .1, 1.0, .5); w.tween_callback(s.queue_free)

# ---- emboscadas
func _herd(dt: float) -> void:
	var pp := m.player.global_position
	for f: Foe in get_tree().get_nodes_in_group("foes"):
		if f.big: continue
		f.home = Vector3(pp.x, f.home.y, pp.z); f.bounds = 11; if f.spawn_t > 0: continue
		var d := f.to_player(); var L := d.length(); var t: float = f.get_meta("lost", 0.0); t = t + dt if L > 1.2 and not m.player.clear_line(pp + Vector3.UP * 1.3, f.global_position + Vector3.UP * 1.3) else 0.0; f.set_meta("lost", t)
		if L > 1.5 and (t > .5 or f.weak and L > 4.5): f.position += d / L * dt * (2.4 if f.weak else 3.6)
		if t > .5 and f.get_meta("thru", 0.0) < m.time: for r: Rect2 in walls: if r.grow(.15).has_point(Vector2(f.position.x - position.x, f.position.z - position.z)): f.set_meta("thru", m.time + 2.0); var at := f.global_position + Vector3.UP * 1.3; Fx.spark(at, f.tint, 1.0, .5); Soulfx.smoke(m, at, f.tint.darkened(.5), .5, 2, .8); Sfx.at("portal", at, .5, 1.6); break

func rouse(pl: Array, cb: Callable) -> void:
	busy = true; done = cb; alive = pl.size(); m.fighting = true; m.wave = []; m.wave_alive = 1; m.wave_t = 9e9; m._goal(); _dismiss(); Sfx.play("lock", .6, .6); Fx.kick(.25); Sfx.music("loop_hospital", .85); for v in veils: if not v.used: v.want = 0.0
	var t := .5; for k in pl: m.later(t, _burst.bind(k)); t += 1.4
## Sai da gaveta, da cama ou da cortina mais perto que esteja à vista; sem nada, sai da parede.
func _burst(k: String) -> void:
	var p := here(); var z := ch(cell(p)); var fw := -m.player.cam.global_basis.z; fw.y = 0; fw = fw.normalized(); var b := {}; var bs := 1e9; var how := ""
	for o in [["drawer", doors], ["bed", beds], ["veil", veils]]:
		for q in o[1]:
			if q.used or o[0] == "drawer" and z != "M" or o[0] != "drawer" and q.zone != z: continue
			var d: Vector3 = q.pos + q.n * 1.1 - p; d.y = 0; var L := d.length(); if L < 2.0 or L > 9.5: continue
			var s: float = absf(L - 4.2) + (1 - fw.dot(d / L)) * 5 + randf() + (q.get("low", 0) * 1.2); if s < bs and m.player.clear_line(m.player.global_position + Vector3.UP * 1.4, global_position + q.pos + q.n * 1.1 + Vector3.UP * 1.4): bs = s; b = q; how = o[0]
	match how:
		"drawer": _from_drawer(b, k)
		"bed": _from_bed(b, k)
		"veil": _from_veil(b, k)
		_: _from_wall(k)
func _from_drawer(q: Dictionary, k: String) -> void:
	q.used = true; var g: Vector3 = global_position + q.pos; var l := Mats.omni(COLD, 0, 6, q.pos + Vector3(0, .1, .6), self); var o: Vector3 = q.pos; var mm: MultiMesh = q.mm; var w := create_tween()
	for i in 3: w.tween_callback(func(): Sfx.at("knock", g, 1.5, .6); Fx.kick(.15)); w.tween_method(func(v: float): mm.set_instance_transform(q.i, Transform3D(Basis.IDENTITY, o + Vector3(0, 0, .05 * sin(PI * v)))); l.light_energy = (i + v) * 1.3, 0.0, 1.0, .26)
	w.tween_callback(func(): Sfx.at("drawer", g, 1.6, .9); Fx.flash(g + Vector3(0, 0, .6), COLD, 9, 9, .5); Soulfx.smoke(m, g + Vector3(0, -.2, .7), Color(.52, .60, .60), .8, 6, 1.5)); w.tween_method(func(v: float): mm.set_instance_transform(q.i, Transform3D(Basis.IDENTITY, o + Vector3(0, 0, v))), 0.0, 1.55, .30).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	w.tween_callback(func(): Sfx.at("scream", g, .9, 1.0); Fx.kick(.45); var f := Vector3(g.x, global_position.y, g.z + 2.0); Fx.ring(f, COLD, 2.8, .5, 1.6); _spawn(k, f)); w.tween_property(l, "light_energy", .8, 1.5); w.tween_interval(6); w.tween_property(l, "light_energy", 0.0, 2); w.tween_callback(l.queue_free)
## O corpo se senta, o lençol sobe e se rasga.
func _from_bed(q: Dictionary, k: String) -> void:
	q.used = true; var s: Dictionary = sheets[q.zone]; var x: Transform3D = s.xf[q.i]; var nul := Transform3D(Basis.from_scale(Vector3.ONE * .0001), x.origin); for o in [s.lie, s.sit]: o.multimesh.set_instance_transform(q.i, nul)
	var par: Node3D = s.lie.get_parent(); var n := Node3D.new(); par.add_child(n); n.transform = x; n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; m.hud.warn_from(n); var g: Vector3 = global_position + q.pos; var l := Mats.omni(COLD, 0, 6, Vector3(0, 1.3, 0), n); var fr := []; for i in 5: var e := Mats.mesh(shroud(i / 4.0), stuff(), Vector3.ZERO, n); e.visible = i == 0; e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; fr.append(e)
	Sfx.at("breath", g, 1.5, .7); Sfx.at("creak", g, 1.0, .8); var w := n.create_tween(); w.tween_method(func(v: float): l.light_energy = 3.5 * v; n.position = x.origin + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * .008; for i in 5: fr[i].visible = i == clampi(roundi(v * 4), 0, 4), 0.0, 1.0, .75).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	w.tween_interval(.35); w.tween_method(func(v: float): fr[4].position.y = v * .9; fr[4].scale = Vector3(1 - .25 * v, 1 + .35 * v, 1 - .2 * v), 0.0, 1.0, .28).set_ease(Tween.EASE_IN)
	w.tween_callback(func(): fr[4].visible = false; var f: Vector3 = Vector3(g.x, global_position.y, g.z) + q.n * 1.75; Sfx.at("cloth", g, 1.6, .8); Sfx.at("scream", g, .9, 1.15); Fx.kick(.45); Fx.flash(g + Vector3.UP * 1.5, COLD, 9, 9, .5); Fx.ring(f, COLD, 2.6, .5, 1.5); Soulfx.motes(m, g + Vector3.UP * 1.5, Color(.50, .50, .45, 1), 40, Vector2(.16, .10), { direction = q.n, spread = 70.0, initial_velocity_min = 1.5, initial_velocity_max = 5.5, gravity = Vector3(0, -3.5, 0), angular_velocity_max = 400.0, lifetime = 1.6 }, 0); Soulfx.smoke(m, g + Vector3.UP * 1.3, Color(.40, .44, .42), .6, 4, 1.0); _spawn(k, f))
	w.tween_property(l, "light_energy", .0, 2.5); w.tween_callback(n.queue_free)
func _from_veil(q: Dictionary, k: String) -> void:
	q.want = 1.0; q.used = true; var g: Vector3 = global_position + q.pos; var x: Transform3D = q.mm.get_instance_transform(q.i); var l := Mats.omni(COLD, 0, 6, q.pos + Vector3(0, 1.5, 0) - q.n * .6, self); Sfx.at("whisper", g, 1.5, .7); var w := create_tween(); w.tween_property(l, "light_energy", 4.0, .9); w.tween_callback(func(): Sfx.at("slash", g, 1.3, .8); Sfx.at("cloth", g, 1.6, 1.0); Soulfx.face(m, Soulfx.CLAW, g + Vector3.UP * 1.4 + q.n * .3, COLD, Color(.1, .3, .25), 1.1, .4, 1.1))
	w.tween_method(func(v: float): q.mm.set_instance_transform(q.i, Transform3D(x.basis.scaled_local(Vector3(1 - .82 * v, 1, 1 + 2 * v)), x.origin + Vector3(0, 0, -.82 * v))), 0.0, 1.0, .22).set_ease(Tween.EASE_OUT); w.tween_callback(func(): q.want = 0.0; var f: Vector3 = g + q.n * 1.5; Sfx.at("scream", g, .9, 1.1); Fx.kick(.45); Fx.flash(g + Vector3.UP * 1.4, COLD, 9, 9, .5); Fx.ring(f, COLD, 2.6, .5, 1.5); _spawn(k, f)); w.tween_property(l, "light_energy", 0.0, 2.0); w.tween_callback(l.queue_free)
func _from_wall(k: String) -> void:
	blackout(.8); var p := m.player.global_position; var b := p + Vector3(3, 0, 0); var fw := -m.player.cam.global_basis.z; for i in 16: var a := atan2(fw.x, fw.z) + (i + 1) / 2 * (PI / 8) * (1 if i % 2 else -1); var q := p + Vector3(sin(a), 0, cos(a)) * 4.2; if ch(cell(q - global_position)) != "." and m.player.clear_line(p + Vector3.UP, q + Vector3.UP): b = q; break
	Fx.sigil(b, COLD, 1.4, 1.4); m.later(.8, func(): Sfx.at("roar", b, .9, 1.2); Fx.flash(b + Vector3.UP * 1.4, COLD, 9, 9, .4); _spawn(k, b))
func _spawn(k: String, at: Vector3) -> void:
	if m.over or m.player.dead: return
	var f: Foe
	if k == "minion": f = Minion.new(); m.add_child(f); f.setup(m, m.player, at); f.gone.connect(m._foe_gone); f.spawn_t = 1.2
	else: f = m.spawn(k, at, at, 11)
	f.gone.connect(func(_f, _c): alive -= 1)

# ---- quadros de luz
## A chave desce, tudo apaga, e quando a luz volta os corpos estão sentados.
func _power(i: int) -> void:
	var q: Dictionary = panels[i]; q.on = true; var g: Vector3 = q.node.global_position; Sfx.play("lock", 1, .7); q.lever.create_tween().tween_property(q.lever, "rotation:x", PI * .86, .18).set_ease(Tween.EASE_IN); m.hud.toast("A energia voltou. Você não está sozinho aqui.", COLD, 3.5)
	m.later(.16, func():
		Sfx.play("zap", 1.1); Fx.kick(.5); Fx.flash(g + q.node.global_basis.z * .6 + Vector3.UP * 1.5, COLD, 12, 9, .4); for k in 5: Soulfx.bolt(m, g + Vector3.UP * 1.5 + q.node.global_basis.z * .2, g + q.node.global_basis.z * randf_range(.3, 1.2) + q.node.global_basis.x * randf_range(-1.6, 1.6) + Vector3.UP * randf_range(.3, 2.7), COLD, .10, .35)
		Soulfx.motes(m, g + Vector3.UP * 1.5 + q.node.global_basis.z * .25, Color(1, .8, .45), 40, Vector2(.025, .05), { direction = q.node.global_basis.z, spread = 60.0, initial_velocity_min = 2.0, initial_velocity_max = 7.0, gravity = Vector3(0, -11, 0) }); q.bulb.material_override = Mats.glow(Color(.25, 1, .5), 2.2); q.light.light_color = Color(.3, 1, .55); q.ring.material_override.set_shader_parameter("color", Color(.3, 1, .55)); blackout(1.1)
		)
	m.later(1.3, func(): power_up(q.zone); power_up("#"); Sfx.play("tube", 1.1); if sheets.has(q.zone): var s: Dictionary = sheets[q.zone]; s.lie.visible = false; s.sit.visible = true; Sfx.play("sting", .9, .8); Sfx.play("gasp", .8, .8); m.hud_glitch(.2))
	m.later(2.7, func(): blackout(.6)); m.fighting = true; m.wave = []; m.wave_alive = 1; m.wave_t = 9e9; _dismiss()
	m.later(3.1, func():
		if sheets.has(q.zone): sheets[q.zone].lie.visible = true; sheets[q.zone].sit.visible = false
		var r: Array = m.roster; var pl: Array = [[r[0], "minion"], [r[2], r[1]], [r[3], "minion", r[0]]][lit].duplicate(); if Game.threat >= 4: pl.append("minion")
		rouse(pl, func(): q.won = true; lit += 1; _won())
		)
func _won() -> void:
	m.gain(int(65 * Game.threat_loot()), 6, m.player.global_position + Vector3.UP * 2); m.player.heal(18); m._goal()
	if lit < 3: m.hud.toast("Quadro %d de 3 ligado. A porta da cirurgia estalou." % lit, COLD, 3.5); Sfx.play("lock", 1, .5); return
	opened = true; m.hud.toast("A cirurgia abriu. Siga a faixa vermelha no chão.", SPOT, 5); Sfx.play("door_slam", 1, .6); Sfx.play("flat", .6, 1, 0); Fx.kick(.4); gate.queue_free(); gate_lamp.material_override = Mats.glow(Color(.25, 1, .5), 1.6); gate_lamp.get_meta("light").light_color = Color(.3, 1, .55); for l in leaves: l.node.create_tween().tween_property(l.node, "rotation:y", 1.75 * l.g, 1.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ---- a cirurgia
func _wake() -> void:
	woke = true; _dismiss(); m.player.area = Rect2(-11.2, -6.4, 22.4, 14.7); for l in leaves: l.node.create_tween().tween_property(l.node, "rotation:y", 0.0, .3).set_ease(Tween.EASE_IN)
	Mats.collider(Vector3(2.7, 4, .3), Vector3(0, 2, GATE), self); Sfx.play("door_slam", 1.1, .7); Fx.kick(.5); spot = Vector3(0, 0, -6.6); spot_k = 0.0; var at := global_position + Vector3(0, 0, -4.2)
	for i in 3: m.later(.55 * i, func(): Sfx.play("beep", 1.2, 1.0, 0))
	m.later(1.6, func(): Sfx.play("flat", 1.0, 1, 0); Sfx.play("lock", 1, .5); spot_k = 1.25; Fx.flash(at + Vector3.UP * 2, SPOT, 9, 10, .4); create_tween().tween_property(self, "spot", Vector3(0, 0, -4.2), 1.0).set_trans(Tween.TRANS_SINE); gallery.set_shader_parameter("power", 1.6)); m.later(2.5, func(): m.wake_boss(at, Cirurgiao.new()))
func dark() -> void: for l in rooms.O.get_children(): if l is OmniLight3D and l != spot_l: l.create_tween().tween_property(l, "light_energy", .35, .4); Fx.spark(l.global_position, COLD, .8)
## Uma maca atravessa a sala na linha do caçador.
func ram(d: float, side: float, delay := .9) -> void:
	var z := clampf(here().z + m.player.velocity.z * .3, -5.8, 7.6); var n := Node3D.new(); add_child(n); n.position = Vector3(-11.6 * side, 0, z); n.rotation.y = PI / 2; n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; Mats.mesh(gurney(), stuff(), Vector3.ZERO, n); Mats.mesh(shroud(1.0), stuff(), Vector3(0, .24, 0), n); if side > 0: n.rotation.y = -PI / 2
	Sfx.at("wheels", n.global_position, 1.6, 1.3); m.hud.warn_from(n); Soulfx.smoke(m, n.global_position + Vector3.UP * .5, Color(.30, .36, .34), .6, 3, .8); for i in 9: Fx.warn(global_position + Vector3((-10.4 + i * 2.6) * side, 0, z), 1.0, delay + .05 * i, Color("ff3d3d"))
	var hit := [false]; var w := n.create_tween(); w.tween_method(func(v: float): n.position.x = (-11.6 - .25 * v) * side; n.rotation.z = sin(v * 50) * .02, 0.0, 1.0, delay); w.tween_callback(func(): Sfx.at("slam", n.global_position, .8, 1.4); Sfx.at("scream", n.global_position, .7, 1.3))
	w.tween_method(func(v: float): n.position.x = lerpf(-11.8, 11.8, v) * side; n.position.y = .05 * absf(sin(v * 40)); if not hit[0] and m.player.global_position.distance_to(n.global_position) < 1.35: hit[0] = true; Fx.kick(.6); m.player.hurt(d, Vector3(side, 0, 0)), 0.0, 1.0, .85); w.tween_callback(func(): Sfx.at("slam", n.global_position, 1.3, .8); Fx.kick(.4); Fx.spark(n.global_position + Vector3.UP * .6, SPOT, 1.5); Soulfx.smoke(m, n.global_position + Vector3.UP * .4, Color(.35, .36, .34), .8, 4, .9); n.queue_free())
## Nuvem de anestésico: machuca quem fica dentro.
func gas(at: Vector3, d: float) -> void: clouds.append({ pos = at, t = 5.0, hit = 0.0, puff = 0.0, d = d }); Sfx.at("sizzle", at, 1.1, .6); Fx.ring(at, SICK, 2.2, .5, 1.0)
func _gas(dt: float, p: Vector3) -> void:
	for c in clouds.duplicate():
		c.t -= dt; c.hit -= dt; c.puff -= dt; if c.puff <= 0: c.puff = .34; Soulfx.smoke(m, c.pos + Vector3.UP * .3, Color(.20, .36, .16), 1.0, 2, 1.3, .3)
		var o: Vector3 = c.pos - global_position - p; o.y = 0; if c.t < 4.4 and o.length() < 2.0 and c.hit <= 0: c.hit = .6; if m.player.hurt(c.d, Vector3.ZERO): m.player.add_corruption(2); m.player.velocity *= .5; Sfx.play("choke", .5, 1.2)
		if c.t <= 0: clouds.erase(c)

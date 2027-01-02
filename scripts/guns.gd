class_name Guns
## Armas do caçador, vistas de perto: perfis chanfrados, três materiais, três chamadas de desenho.
static var _c := {}

static func make(id: String) -> Node3D:
	var n := Node3D.new(); var mz := Marker3D.new(); mz.name = "Muzzle"; mz.position = Vector3(0, .135, .58) if id == "pistol" else Vector3(0, .13, .98); n.add_child(mz)
	if not _c.has(id): _c[id] = _pistol() if id == "pistol" else _shotgun()
	var col: Color = Game.WEAPONS[id].color; var mats := [Mats.solid(Color(.075, .08, .10), .42, .75), Mats.solid(Color(.46, .48, .52), .28, .85), Mats.solid(Color(.17, .075, .04), .55), Mats.glow(col, 2.2)]
	for i in 4: if _c[id][i]: Mats.mesh(_c[id][i], mats[i], Vector3.ZERO, n)
	# peças que se mexem: ferrolho e pente, ou os canos que se abrem
	for q in ([["Slide", 4, Vector3.ZERO], ["Mag", 8, Vector3.ZERO]] if id == "pistol" else [["Break", 4, HINGE]]):
		var g := Node3D.new(); g.name = q[0]; g.position = q[2]; n.add_child(g); for i in 4: if _c[id][q[1] + i]: Mats.mesh(_c[id][q[1] + i], mats[i], -(q[2] as Vector3), g)
	if id == "shotgun": n.remove_child(mz); n.get_node("Break").add_child(mz); mz.position -= HINGE
	return n
const HINGE := Vector3(0, .07, .13)
static func muzzle(g: Node3D) -> Node3D: return g.find_child("Muzzle", true, false)

## Câmera espiritual: caixa de madeira e latão, fole, lente e o prato do clarão.
static func camera() -> Node3D:
	var n := Node3D.new(); var wood := Mats.solid(Color(.16, .075, .04), .5); var brass := Mats.solid(Color(.62, .44, .18), .3, .85); var black := Mats.solid(Color(.05, .05, .06), .7); var gl := Mats.glow(Color(.55, .8, 1), 1.6)
	Mats.box(Vector3(.17, .125, .06), wood, Vector3.ZERO, n); Mats.box(Vector3(.178, .012, .066), brass, Vector3(0, .060, 0), n); Mats.box(Vector3(.178, .012, .066), brass, Vector3(0, -.060, 0), n); Mats.box(Vector3(.05, .032, .05), black, Vector3(0, .083, 0), n); Mats.box(Vector3(.032, .018, .004), gl, Vector3(0, .083, .026), n)
	for i in 4: Mats.box(Vector3(.12 - i * .012, .10 - i * .011, .012), black if i % 2 == 0 else wood, Vector3(0, -.004, -.038 - i * .014), n)
	var l := Mats.cyl(.034, .038, .05, brass, Vector3(0, -.004, -.115), n); l.rotation.x = PI / 2; var rod := Mats.cyl(.006, .006, .12, brass, Vector3(-.10, .05, 0), n); rod.rotation.z = .25
	var d := Mats.cyl(.052, .018, .03, brass, Vector3(-.118, .125, -.012), n); d.rotation.x = -PI / 2; Mats.sphere(.017, gl, Vector3(-.118, .125, -.03), n); Mats.box(Vector3(.09, .055, .003), black, Vector3(0, -.008, .0315), n); var g2 := Mats.glow(Color(1, .5, .2), 1.2); for i in 3: Mats.box(Vector3(.008, .008, .004), g2 if i == 0 else brass, Vector3(.066, .03 - i * .02, .031), n)
	for m in n.find_children("*", "GeometryInstance3D", true, false): m.layers = 1 << 11; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

static func _st() -> Array:
	var a := []
	for i in 4: var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); a.append(s)
	return a
static func _end(a: Array) -> Array:
	return a.map(func(s):
		var m: ArrayMesh = s.commit(); return m if m.get_surface_count() else null)
## Barra de seção chanfrada ao longo de Z; `rx` inclina; `k` afina a ponta.
static func _bar(s: SurfaceTool, p: Vector3, w: float, h: float, l: float, c := .012, rx := 0.0, k := 1.0) -> void:
	var x := w / 2; var y := h / 2; var o := [Vector2(x - c, -y), Vector2(x, -y + c), Vector2(x, y - c), Vector2(x - c, y), Vector2(-x + c, y), Vector2(-x, y - c), Vector2(-x, -y + c), Vector2(-x + c, -y)]; _ext(s, o, p, l, rx, k)
static func _rod(s: SurfaceTool, p: Vector3, r: float, l: float, n := 12) -> void:
	var o := []; for i in n: o.append(Vector2.from_angle(TAU * i / n) * r)
	_ext(s, o, p, l, 0, 1)
static func _ext(s: SurfaceTool, o: Array, p: Vector3, l: float, rx: float, k: float) -> void:
	var b := Basis(Vector3.RIGHT, rx); var n := o.size()
	var f := func(i: int, z: float) -> Vector3:
		var q: Vector2 = o[i % n] * (k if z > 0 else 1.0); return p + b * Vector3(q.x, q.y, z * l / 2)
	for i in n:
		var a: Vector3 = f.call(i, -1.0); var c: Vector3 = f.call(i + 1, -1.0); var d: Vector3 = f.call(i + 1, 1.0); var e: Vector3 = f.call(i, 1.0); var nn := (c - a).cross(e - a).normalized()
		for v in [a, d, c, a, e, d]: s.set_normal(nn); s.add_vertex(v)
		if i > 0 and i < n - 1:
			for v in [f.call(0, 1.0), f.call(i + 1, 1.0), f.call(i, 1.0)]: s.set_normal(b * Vector3.BACK); s.add_vertex(v)
			for v in [f.call(0, -1.0), f.call(i, -1.0), f.call(i + 1, -1.0)]: s.set_normal(b * Vector3.FORWARD); s.add_vertex(v)

static func _pistol() -> Array:
	var a := _st(); var D: SurfaceTool = a[0]; var M: SurfaceTool = a[1]; var W: SurfaceTool = a[2]; var G: SurfaceTool = a[3]
	_bar(D, Vector3(0, .078, .175), .062, .05, .36, .008); _bar(M, Vector3(0, .101, .175), .058, .008, .37, .001); _rod(M, Vector3(0, .135, .30), .024, .44, 14); _rod(D, Vector3(0, .135, .5215), .015, .004, 12) # armação e cano
	_bar(D, Vector3(0, -.055, -.035), .056, .105, .26, .014, -PI / 2 + .24); for x in [-1, 1]: _bar(W, Vector3(.029 * x, -.05, -.034), .012, .082, .19, .005, -PI / 2 + .24)
	_bar(D, Vector3(0, .008, .135), .018, .010, .10, .003); _bar(D, Vector3(0, .032, .186), .018, .060, .010, .003); _bar(M, Vector3(0, .032, .125), .012, .044, .012, .003, .3) # guarda e gatilho
	_bar(M, Vector3(0, .150, -.050), .020, .040, .026, .005, -.5) # cão
	_rod(M, Vector3(0, .038, .30), .019, .13, 10); _rod(G, Vector3(0, .038, .368), .013, .006, 10)
	var b := _st(); D = b[0]; M = b[1]; W = b[2]; G = b[3] # ferrolho
	_bar(D, Vector3(0, .140, .205), .074, .082, .47, .018); _bar(M, Vector3(0, .187, .205), .034, .012, .45, .003); _bar(M, Vector3(0, .118, .205), .0765, .008, .44, .001); _rod(M, Vector3(0, .135, .462), .034, .050, 14); for z in [.45, .47]: _bar(D, Vector3(0, .174, z), .046, .008, .010, .001)
	for i in 7: for x in [-1, 1]: _bar(M, Vector3(.0375 * x, .143, -.012 + i * .014), .004, .058, .005, .001)
	_bar(G, Vector3(0, .203, .415), .009, .022, .020, .002); for x in [-1, 1]: _bar(D, Vector3(.021 * x, .203, .0), .016, .026, .022, .003); _bar(G, Vector3(.021 * x, .208, -.012), .006, .008, .004, .001)
	for i in 4: for x in [-1, 1]: _bar(G, Vector3(.0375 * x, .146, .14 + i * .062), .003, .030 - .004 * (i % 2), .012, .001); _bar(G, Vector3(.0375 * x, .146, .155 + i * .062), .003, .006, .024, .001) # runas
	_bar(M, Vector3(.0372, .150, .075), .003, .030, .060, .001) # janela de ejeção
	var c := _st(); _bar(c[1], Vector3(0, -.06, -.037), .040, .072, .25, .008, -PI / 2 + .24); _bar(c[1], Vector3(0, -.19, -.068), .066, .116, .022, .01, -PI / 2 + .24); _rod(c[3], Vector3(0, .075, .005), .012, .03, 8) # pente
	return _end(a) + _end(b) + _end(c)

static func _shotgun() -> Array:
	var a := _st(); var D: SurfaceTool = a[0]; var M: SurfaceTool = a[1]; var W: SurfaceTool = a[2]; var G: SurfaceTool = a[3]
	for x in [-.040, .040]: _bar(M, Vector3(x * .9, .195, -.035), .018, .046, .024, .005, -.6)
	_bar(M, Vector3(0, .118, .04), .118, .112, .20, .022); _bar(D, Vector3(0, .118, .04), .121, .05, .15, .004)
	_bar(W, Vector3(0, .0, -.085), .054, .088, .20, .018, -PI / 2 + .75, .85); _bar(M, Vector3(0, -.078, -.157), .050, .080, .018, .012, -PI / 2 + .75) # cano serrado: só a empunhadura
	_bar(D, Vector3(0, .018, .05), .018, .010, .13, .003); _bar(D, Vector3(0, .042, .112), .018, .05, .010, .003); for z in [.03, .065]: _bar(M, Vector3(0, .042, z), .010, .040, .010, .003, .3)
	for i in 4: _rod(M, Vector3(.073, .118, -.02 + i * .038), .001, .001, 6); _bar(W, Vector3(.0625, .118, -.018 + i * .038), .012, .062, .024, .005); _bar(G, Vector3(.0690, .118, -.018 + i * .038), .002, .040, .008, .0005); _bar(M, Vector3(.0635, .082, -.018 + i * .038), .014, .014, .026, .003)
	var b := _st(); D = b[0]; M = b[1]; W = b[2]; G = b[3] # canos: dobram para baixo na recarga
	for x in [-.040, .040]:
		_rod(M, Vector3(x, .13, .54), .038, .82, 16); _rod(D, Vector3(x, .13, .952), .028, .004, 14); _rod(D, Vector3(x, .13, .129), .030, .004, 14); for z in [.90, .36]: _rod(D, Vector3(x, .13, z), .0425, .022, 16)
	_bar(D, Vector3(0, .170, .54), .018, .014, .80, .003); _bar(G, Vector3(0, .184, .92), .010, .018, .014, .003); _bar(W, Vector3(0, .075, .40), .088, .056, .34, .020, 0, .8)
	return _end(a) + _end(b)

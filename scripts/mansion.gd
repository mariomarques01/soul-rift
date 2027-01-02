class_name Mansion extends Node3D
## Mansão Vesper: 3x3 salas ligadas por uma árvore aleatória, com temas embaralhados.

const S := 12.0
const H := 4.3
const DOOR := 2.6
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
var rng := RandomNumberGenerator.new()
var rooms := {}      # Vector2i -> { node, doors, theme, lights, name, barriers, role }
var start := Vector2i(1, 2)
var boss := Vector2i(1, 0)
var seals: Array[Vector2i] = []
var extras: Array[Vector2i] = []

const THEMES := {
	hall = ["Saguão", Color(.10, .08, .15), Color(.17, .13, .24), Color(1, .62, .3)],
	library = ["Biblioteca", Color(.07, .12, .10), Color(.12, .19, .15), Color(1, .7, .35)],
	dining = ["Sala de Jantar", Color(.16, .06, .07), Color(.25, .10, .10), Color(1, .55, .3)],
	bedroom = ["Quarto da Noiva", Color(.17, .11, .15), Color(.26, .17, .23), Color(1, .55, .75)],
	living = ["Sala de Estar", Color(.08, .10, .16), Color(.14, .17, .26), Color(1, .65, .35)],
	chapel = ["Capela", Color(.10, .09, .13), Color(.19, .16, .12), Color(.5, 1, .7)],
	storage = ["Depósito", Color(.11, .10, .09), Color(.15, .135, .12), Color(.9, .7, .45)],
	study = ["Escritório", Color(.13, .09, .06), Color(.21, .15, .10), Color(1, .7, .4)],
	gate = ["Ala Norte", Color(.06, .09, .10), Color(.10, .15, .16), Color(.45, 1, .7)],
}

func generate(seed_v: int) -> void:
	rng.seed = seed_v
	for x in 3: for y in 3: rooms[Vector2i(x, y)] = { doors = {}, lights = [], barriers = [], role = "" }
	var seen := [start]; var stack := [start] # árvore geradora
	while stack:
		var c: Vector2i = stack[-1]; var o := []
		for d in DIRS: if rooms.has(c + d) and not (c + d) in seen: o.append(d)
		if o.is_empty(): stack.pop_back(); continue
		var d: Vector2i = o[rng.randi() % o.size()]; _link(c, d); seen.append(c + d); stack.append(c + d)
	for i in 3: # atalhos evitam becos longos
		var c := Vector2i(rng.randi() % 3, rng.randi() % 3); var d: Vector2i = DIRS[rng.randi() % 4]
		if rooms.has(c + d): _link(c, d)
	var dist := distances(start); var others: Array = rooms.keys().filter(func(k): return k != start and k != boss); others.sort_custom(func(a, b): return dist[a] < dist[b])
	seals = [others[1], others[3], others[6]]
	for k in others: if not k in seals: extras.append(k)
	var th := ["library", "dining", "bedroom", "living", "chapel", "storage", "study"]
	for i in range(th.size() - 1, 0, -1): var j := rng.randi() % (i + 1); var t: String = th[i]; th[i] = th[j]; th[j] = t
	for k in rooms:
		var r: Dictionary = rooms[k]; r.theme = "hall" if k == start else "gate" if k == boss else th.pop_back(); r.name = THEMES[r.theme][0]; _build(k, r)

func _link(c: Vector2i, d: Vector2i) -> void: rooms[c].doors[d] = true; rooms[c + d].doors[-d] = true
func distances(from: Vector2i) -> Dictionary:
	var out := { from: 0 }; var q := [from]
	while q:
		var c: Vector2i = q.pop_front()
		for d in rooms[c].doors: if not out.has(c + d): out[c + d] = out[c] + 1; q.append(c + d)
	return out
func center(k: Vector2i) -> Vector3: return Vector3((k.x - 1) * S, 0, (k.y - 2) * S)
func at(p: Vector3) -> Vector2i: return Vector2i(clampi(int(round(p.x / S)) + 1, 0, 2), clampi(int(round(p.z / S)) + 2, 0, 2))

func _build(k: Vector2i, r: Dictionary) -> void:
	var n := Node3D.new(); n.position = center(k); add_child(n); r.node = n; var t: Array = THEMES[r.theme]; var wall := Mats.room(0, t[1], t[2]); var stone: bool = r.theme in ["chapel", "gate"]
	if stone: wall = Mats.room(3, t[1] * 1.3, t[2] * 1.3)
	Mats.box(Vector3(S, .2, S), Mats.room(3, Color(.12, .12, .15), Color(.2, .19, .22)) if stone else Mats.room(1, t[1], t[2], Color(.15, .085, .055)), Vector3(0, -.1, 0), n); Mats.box(Vector3(S, .2, S), Mats.room(2, Color(.10, .09, .10), Color(.15, .135, .14)), Vector3(0, H + .1, 0), n)
	var h := S / 2; var trim := Mats.room(2, Color(.10, .06, .04), Color(.15, .09, .06))
	for d in DIRS:
		var w := Node3D.new(); n.add_child(w); w.rotation.y = atan2(-d.x, -d.y); w.position = Vector3(d.x, 0, d.y) * (h - .1) # -Z local aponta para fora… +Z para dentro
		if r.doors.has(d):
			var sw := (S - DOOR) / 2
			for s in [-1, 1]: Mats.box(Vector3(sw, H, .2), wall, Vector3(s * (DOOR + sw) / 2, H / 2, 0), w, true); Mats.box(Vector3(.2, 3.1, .34), trim, Vector3(s * (DOOR / 2 + .02), 1.55, 0), w)
			Mats.box(Vector3(DOOR, H - 3, .2), wall, Vector3(0, 3 + (H - 3) / 2, 0), w, true); Mats.box(Vector3(DOOR + .4, .22, .34), trim, Vector3(0, 3.05, 0), w)
		else:
			Mats.box(Vector3(S, H, .2), wall, Vector3(0, H / 2, 0), w, true)
			var pick := rng.randi() % 2; var px := rng.randf_range(-1, 1); var tilt := rng.randf_range(-.12, .12)
			if k != boss and not rooms.has(k + d) and (pick == 0 or stone or not r.has("win")): r.win = true; _window(w)
			elif not stone: _portrait(w, px, tilt)
	_furnish(r.theme, n, r)
	var mist := Mats.mesh(Mats.plane(), Mats.shader("mist", { amount = .34 }), Vector3(0, .22, 0), n); mist.scale = Vector3(h, 1, h); mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.lights.append(Mats.omni(t[3], 2.6, 10.5, Vector3(0, 3.1, 0), n))
	_chandelier(n, t[3]); _dust(n); _dress(n, stone)

func _chandelier(n: Node3D, c: Color) -> void:
	var iron := Mats.solid(Color(.08, .07, .07), .5, .5); Mats.cyl(.02, .02, .9, iron, Vector3(0, H - .45, 0), n); var t := TorusMesh.new(); t.inner_radius = .42; t.outer_radius = .47; t.rings = 20; t.ring_segments = 6; Mats.mesh(t, iron, Vector3(0, H - .9, 0), n)
	var wax := []; var fl := []; for i in 5: var a := TAU * i / 5; var p := Vector3(cos(a) * .45, H - .8, sin(a) * .45); wax.append(Transform3D(Basis.from_scale(Vector3(.06, .16, .06)), p)); fl.append(Transform3D(Basis.from_scale(Vector3(.07, .11, .07)), p + Vector3.UP * .12))
	var w := CylinderMesh.new(); w.top_radius = .5; w.bottom_radius = .5; w.height = 1; w.radial_segments = 8; w.rings = 0; many(w, Mats.solid(Color(.7, .65, .55)), wax, n); var s := SphereMesh.new(); s.radius = .5; s.height = 1; s.radial_segments = 8; s.rings = 4; many(s, Mats.glow(c, 3), fl, n)

## Muitas peças iguais numa só chamada de desenho.
static func many(me: Mesh, mat: Material, xf: Array, par: Node3D) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = me; mm.instance_count = xf.size()
	for i in xf.size(): mm.set_instance_transform(i, xf[i])
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = mat; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; par.add_child(o); return o
func _panel(w: Node3D, mode: int, size: Vector2, p: Vector3) -> MeshInstance3D:
	var q := QuadMesh.new(); q.size = size; return Mats.mesh(q, Mats.shader("picture", { mode = mode, seed = rng.randf() * 9, size = size }), p, w)
func _portrait(w: Node3D, x: float, tilt: float) -> void: var o := _panel(w, 0, Vector2(1.35, 1.75), Vector3(x, 2.48, .135)); o.name = "pictureframe"; o.rotation = Vector3(.03, 0, tilt)
func _window(w: Node3D) -> void:
	_panel(w, 1, Vector2(2.3, 2.85), Vector3(0, 2.5, .125))
	var f := Mats.mesh(Mats.plane(), Mats.shader("gloom", { mode = 0 }), Vector3(0, .018, 2.5), w); f.scale = Vector3(1.15, 1, 1.9); f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var b := Mats.mesh(Mats.quad(), Mats.shader("gloom", { mode = 1 }), Vector3(0, 1.85, 1.75), w); b.rotation.x = -.80; b.scale = Vector3(1.0, 2.45, 1); b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
## Vigas no teto, teias nos cantos e papéis pelo chão.
func _dress(n: Node3D, stone: bool) -> void:
	var xf := []; for z in [-4.2, -1.4, 1.4, 4.2]: xf.append(Transform3D(Basis.from_scale(Vector3(.26, .30, S)), Vector3(z, H - .15, 0)))
	for x in [-5.75, 5.75]: xf.append(Transform3D(Basis.from_scale(Vector3(S, .34, .30)), Vector3(0, H - .17, x)))
	many(BoxMesh.new(), Mats.room(4, Color(.10, .10, .115), Color(.17, .165, .17)) if stone else Mats.room(1, Color.BLACK, Color.BLACK, Color(.075, .045, .032)), xf, n)
	var web := []; for a in 4: if rng.randf() < .75: var s := rng.randf_range(.9, 1.6); web.append(Transform3D(Basis(Vector3.UP, PI / 4 + a * PI / 2).scaled_local(Vector3(s, s, 1)), Vector3.ZERO)); var b: Basis = web[-1].basis; web[-1].origin = Vector3(signf(b.x.x) * -5.72, H - .36, signf(b.x.z) * -5.45) + b.x * .5 - Vector3.UP * s * .5
	if web: var q := QuadMesh.new(); q.size = Vector2.ONE; many(q, Mats.shader("gloom", { mode = 2, color = Color(.62, .66, .72) }), web, n)
	if stone: return
	var pap := []; for i in 16: pap.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.RIGHT, rng.randf_range(-.04, .04)).scaled_local(Vector3(.11, 1, .15)), Vector3(rng.randf_range(-5, 5), .022 + .0015 * i, rng.randf_range(-5, 5))))
	many(Mats.plane(), Mats.solid(Color(.30, .27, .21), .95), pap, n)
## As velas nunca ficam quietas.
func _process(_d: float) -> void:
	var t := Time.get_ticks_msec() * .001
	for k in rooms: if rooms[k].node.visible: for l in rooms[k].lights: var s: float = t + k.x * 7.0 + k.y * 3.0; l.light_energy = 3.9 * (.86 + .07 * sin(s * 7.3) + .05 * sin(s * 12.7 + 1.0) + .06 * sin(s * 2.1))

func _dust(n: Node3D) -> void:
	var p := CPUParticles3D.new(); var q := QuadMesh.new(); q.size = Vector2(.035, .035); p.mesh = q; p.amount = 22; p.lifetime = 7; p.preprocess = 7; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(5, 1.7, 5); p.position.y = 1.9; p.gravity = Vector3.ZERO; p.initial_velocity_min = .05; p.initial_velocity_max = .22; p.direction = Vector3.UP; p.spread = 90
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.albedo_color = Color(.4, .6, .9, .6); m.albedo_texture = Fx._dot(); p.material_override = m; n.add_child(p)

func _furnish(th: String, n: Node3D, r: Dictionary) -> void:
	# cantos e paredes laterais; centro e portas ficam livres
	var C := 4.9
	match th:
		"hall":
			Mats.prop("rug_rectangle_A", n, Vector3(0, .01, 0), 0, 1.6); for s in [-1, 1]: Mats.prop("cabinet_small_decorated", n, Vector3(C * s, 0, -4.6), -PI / 2 * s, 1.3, true); Mats.prop("armchair", n, Vector3(4.4 * s, 0, 4.2), -PI * .75 * s, 1.3, true); Mats.prop("column", n, Vector3(3.1 * s, 0, -3.1), 0, .95, true)
		"library":
			for s in [-1, 1]:
				for z in [-3.9, 3.9]: Mats.prop("shelf_B_large_decorated", n, Vector3(5.35 * s, 1.9, z), -PI / 2 * s, 1.5); _case(n, Vector3(5.3 * s, 0, z), s)
			Mats.prop("table_medium_long", n, Vector3(-3, 0, 3.4), .4, 1.2, true); Mats.prop("book_set", n, Vector3(-3, 1.2, 3.4), .6, 1.2); Mats.prop("armchair", n, Vector3(3.4, 0, -4.1), -.5, 1.3, true)
		"dining":
			Mats.prop("table_long_broken", n, Vector3(-3.6, 0, -2.9), PI / 2, 1, true); for p in [[-4.8, 3.6, .7], [4.6, 4.2, 2.4], [2.9, -4.5, .2]]: Mats.prop("chair_A_wood", n, Vector3(p[0], 0, p[1]), p[2], 1.3, true)
			Mats.prop("cabinet_medium", n, Vector3(5.1, 0, -3.8), -PI / 2, 1.3, true); Mats.prop("barrel_large", n, Vector3(4.7, 0, 2.6), 0, .7, true)
		"bedroom":
			Mats.prop("bed_double_A", n, Vector3(-4.0, 0, -3.9), 0, 1.35, true, Color(.6, .45, .55)); Mats.prop("rug_oval_B", n, Vector3(0, .01, 0), 0, 1.7); Mats.prop("lamp_standing", n, Vector3(-4.9, 0, 3.9), 0, 1.3, true); Mats.prop("cabinet_medium", n, Vector3(5.1, 0, 3.8), -PI / 2, 1.3, true); Mats.prop("candle_triple", n, Vector3(4.6, 0, -4.6), 0, 1.5)
		"living":
			Mats.prop("couch", n, Vector3(-4.4, 0, 3.7), PI * .75, 1.35, true); Mats.prop("table_low", n, Vector3(-2.9, 0, 2.3), .3, 1.3, true); Mats.prop("armchair", n, Vector3(4.3, 0, 4), -PI * .7, 1.3, true); Mats.prop("lamp_standing", n, Vector3(4.9, 0, -4.8), 0, 1.3, true); Mats.prop("rug_rectangle_A", n, Vector3(0, .01, 0), .2, 1.5)
		"chapel":
			for s in [-1, 1]: for z in [-3.4, 3.4]: Mats.prop("pillar", n, Vector3(3.9 * s, 0, z), 0, 1.25, true); Mats.prop("skull_candle", n, Vector3(4.9 * s, 0, z + .9), 0, 1.3)
			Mats.prop("coffin_decorated", n, Vector3(-4.7, 0, 0) if not r.doors.has(Vector2i(-1, 0)) else Vector3(-2.7, 0, -4.7), 0, 1.1, true)
		"storage":
			Mats.prop("crates_stacked", n, Vector3(-4.2, 0, -4.2), .3, 1, true); Mats.prop("barrel_large", n, Vector3(4.5, 0, -4.4), 0, .8, true); Mats.prop("rubble_large", n, Vector3(4.1, 0, 4), 1, .8, true); Mats.prop("shelf_A_big", n, Vector3(-5.5, 1.8, 3.8), PI / 2, 1.6); Mats.prop("barrel_large", n, Vector3(-4.6, 0, 4.1), 0, .65, true)
		"study":
			Mats.prop("table_medium_long", n, Vector3(3.5, 0, -3.5), -.6, 1.3, true); Mats.prop("book_set", n, Vector3(3.5, 1.3, -3.5), 0, 1.2); Mats.prop("chair_A_wood", n, Vector3(4.6, 0, -4.7), -.6, 1.3, true); _case(n, Vector3(-5.3, 0, -3.9), -1); _case(n, Vector3(-5.3, 0, 3.9), -1); Mats.prop("couch", n, Vector3(4.4, 0, 3.9), -PI * .75, 1.3, true)
		"gate":
			for s in [-1, 1]: Mats.prop("lantern_standing", n, Vector3(2.6 * s, 0, -4.9), 0, 1.3); Mats.prop("gravestone", n, Vector3(4.6 * s, 0, 3.6), -.6 * s, 1.2, true); Mats.prop("rubble_large", n, Vector3(4.5 * s, 0, -3.8), s, .7, true)
			Mats.prop("arch_gate", n, Vector3(0, 0, -5.3), 0, 1.05, true); Mats.prop("ribcage", n, Vector3(-3.4, 0, .9), .6, 1.2)

func _case(n: Node3D, p: Vector3, s: int) -> void: # estante cheia de livros
	var w := Mats.room(2, Color(.13, .075, .05), Color(.19, .11, .07)); var b := Node3D.new(); b.position = p; b.rotation.y = -PI / 2 * s; n.add_child(b); Mats.collider(Vector3(2.6, 3, .6), p + Vector3(0, 1.5, 0), n, PI / 2)
	Mats.box(Vector3(2.6, 3.1, .08), w, Vector3(0, 1.55, -.24), b); for x in [-1.3, 1.3]: Mats.box(Vector3(.1, 3.1, .5), w, Vector3(x, 1.55, 0), b)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; var bm := BoxMesh.new(); bm.size = Vector3.ONE; mm.mesh = bm; var tr := []; var cs := []
	for y in 5:
		Mats.box(Vector3(2.6, .07, .5), w, Vector3(0, .08 + y * .74, 0), b); if y == 4: break
		var x := -1.2
		while x < 1.15:
			var bw := rng.randf_range(.06, .14); var bh := rng.randf_range(.38, .6)
			if rng.randf() > .12: tr.append(Transform3D(Basis(Vector3.BACK, rng.randf_range(-.06, .06)).scaled(Vector3(bw, bh, .3)), Vector3(x + bw / 2, .12 + y * .74 + bh / 2, .03))); cs.append(Color.from_hsv([.0, .08, .35, .6, .95][rng.randi() % 5], .5, rng.randf_range(.1, .26)))
			x += bw + .012
	mm.instance_count = tr.size(); for i in tr.size(): mm.set_instance_transform(i, tr[i]); mm.set_instance_color(i, cs[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = .8; mi.material_override = m; b.add_child(mi)

func lock(k: Vector2i, on: bool) -> void:
	var r: Dictionary = rooms[k]; for b in r.barriers: b.queue_free()
	r.barriers.clear(); if not on: return
	for d in r.doors:
		var b := Node3D.new(); r.node.add_child(b); b.position = Vector3(d.x, 0, d.y) * (S / 2 - .1); b.rotation.y = atan2(-d.x, -d.y); var q := Mats.mesh(Mats.quad(), Mats.shader("ring", { mode = 4, color = Color("a45bff") }), Vector3(0, 1.5, 0), b); q.scale = Vector3(DOOR / 2, 1.5, 1); Mats.collider(Vector3(DOOR, 3, .3), Vector3(0, 1.5, 0), b); r.barriers.append(b)

## Mostra só o que pode ser visto: a sala atual, as vizinhas e a linha reta entre portas.
func cull(k: Vector2i) -> void:
	var vis := { k: true }
	for d in DIRS:
		var c := k
		while rooms[c].doors.has(d): c += d; vis[c] = true
	for r in rooms: rooms[r].node.visible = vis.has(r)

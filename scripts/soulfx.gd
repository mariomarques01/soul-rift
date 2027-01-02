class_name Soulfx
## Peças dos efeitos dos poderes: cortes, chamas, vórtices, cascas de energia, rachaduras, garras e correntes.

const SLASH := 0
const FLAME := 1
const VORTEX := 2
const SHELL := 3
const CRACK := 4
const BOLT := 5
const EYE := 6
const CLAW := 7
const SMOKE := 8
const AURA := 13
const COMET := 14
static var _arc := {}
static var _ball: SphereMesh
static var _link: TorusMesh

static func mat(mode: int, c1: Color, c2 := Color.BLACK, prog := 1.0, power := 1.0) -> ShaderMaterial: return Mats.shader("soulfx", { mode = mode, c1 = c1, c2 = c2, prog = prog, power = power, seed = randf() * 9 })
static func _add(par: Node, me: Mesh, m: ShaderMaterial) -> MeshInstance3D: var n := Mats.mesh(me, m, Vector3.ZERO, par); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; return n
static func quad(par: Node, m: ShaderMaterial) -> MeshInstance3D: return _add(par, Mats.quad(), m)
static func low() -> bool: return Game.opt.quality == 0
static func _par(k: StringName, m: ShaderMaterial) -> Callable: return func(v): m.set_shader_parameter(k, v)

## Casca de energia que se abre e se rompe; `inward` implode.
static func shell(par: Node, at: Vector3, c: Color, r: float, dur: float, inward := false) -> void:
	if _ball == null: _ball = SphereMesh.new(); _ball.radius = 1; _ball.height = 2; _ball.radial_segments = 28; _ball.rings = 14
	var m := mat(SHELL, c, Color.BLACK, 0.0, 1.35); var n := _add(par, _ball, m); n.global_position = at; n.scale = Vector3.ONE * (r if inward else .15); var w := n.create_tween().set_parallel(); w.tween_property(n, "scale", Vector3.ONE * (.05 if inward else r), dur).set_ease(Tween.EASE_IN if inward else Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC); w.tween_property(n, "rotation:y", 1.4, dur)
	if not inward: w.tween_method(_par("prog", m), .05, 1.15, dur).set_ease(Tween.EASE_IN)
	w.chain().tween_callback(n.queue_free)
## Chão que racha e brilha por dentro.
static func crack(par: Node, at: Vector3, c: Color, r: float, dur: float) -> void:
	var m := mat(CRACK, c, Color.BLACK, 0.0, 2.0); var n := _add(par, Mats.plane(), m); n.global_position = at + Vector3.UP * (.035 + randf() * .012); n.scale = Vector3(r, 1, r); n.rotation.y = randf() * TAU
	var w := n.create_tween(); w.tween_method(_par("prog", m), .1, 1.35, .22).set_ease(Tween.EASE_OUT); w.tween_method(_par("power", m), 2.0, .8, maxf(.1, dur * .5)); w.tween_method(_par("power", m), .8, 0.0, maxf(.1, dur * .5)); w.tween_callback(n.queue_free)
## Língua de fogo em pé, sempre de frente para a câmera.
static func flame(par: Node, at: Vector3, c: Color, c2: Color, size: Vector2, dur: float) -> MeshInstance3D:
	var m := mat(FLAME, c, c2, 1.0, 0.0); m.set_shader_parameter("upright", true); var n := quad(par, m); n.scale = Vector3(size.x, size.y, 1); n.global_position = at + Vector3.UP * size.y * .93; n.extra_cull_margin = 2
	if dur > 0: var w := n.create_tween(); w.tween_method(_par("power", m), 0.0, 1.35, .12); w.tween_interval(maxf(.01, dur - .55)); w.tween_method(_par("power", m), 1.35, 0.0, .43); w.tween_callback(n.queue_free)
	return n
static func flames(par: Node, at: Vector3, c: Color, c2: Color, r: float, size: float, n: int, dur: float) -> void:
	for i in (ceili(n * .5) if low() else n): var a := TAU * i / n + randf(); flame(par, at + Vector3(cos(a), 0, sin(a)) * r * randf_range(.6, 1.0), c, c2, Vector2(size * .55, size) * randf_range(.75, 1.2), dur * randf_range(.8, 1.1))
## Imagem de frente para a câmera: garras, fumaça, olho.
static func face(par: Node, mode: int, at: Vector3, c: Color, c2: Color, size: float, dur: float, grow := 1.0, roll := 0.0) -> MeshInstance3D:
	var m := mat(mode, c, c2, 0.0 if mode == CLAW else 1.0, 1.5); var n := quad(par, m); var cam := par.get_viewport().get_camera_3d(); n.global_position = at; if cam: n.global_basis = cam.global_basis.rotated(cam.global_basis.z, roll)
	n.scale = Vector3.ONE * size; var w := n.create_tween().set_parallel(); if mode == CLAW: w.tween_method(_par("prog", m), 0.0, 1.0, minf(.14, dur * .4))
	w.tween_property(n, "scale", Vector3.ONE * size * grow, dur).set_ease(Tween.EASE_OUT); w.tween_method(_par("power", m), 1.5, 0.0, dur * .6).set_delay(dur * .4); w.chain().tween_callback(n.queue_free); return n
static func smoke(par: Node, at: Vector3, c: Color, r: float, n: int, dur: float, core := .12) -> void:
	for i in (ceili(n * .5) if low() else n): var q := Vector3(randf_range(-1, 1), randf_range(0, 1.4), randf_range(-1, 1)) * r; var s := face(par, SMOKE, at + q, c, c * core, randf_range(.5, .9) * r, dur * randf_range(.7, 1.1), 1.9, randf() * TAU); s.create_tween().tween_property(s, "global_position", at + q * 1.7 + Vector3.UP * .5, dur)
## Arco de lâmina em volta da origem do nó.
static func arc(par: Node, c: Color, r: float, w: float, ang: float) -> MeshInstance3D:
	var k := "%.1f %.1f %.1f" % [r, w, ang]
	if not _arc.has(k):
		var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); var N := 40
		for j in N * 6:
			var i := j / 6; var q: Array = [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]][j % 6]
			var u: float = float(i + q[0]) / N; var a := lerpf(ang, -ang, u); var th: float = w * (.15 + .85 * pow(sin(PI * clampf(u, .001, .999)), .8)); var d := Vector3(-sin(a), 0, -cos(a)); s.set_uv(Vector2(u, q[1])); s.add_vertex(d * (r - th * (1 - q[1])))
		_arc[k] = s.commit()
	return _add(par, _arc[k], mat(SLASH, c, Color.BLACK, 0.0, 1.6))
## Raio grosso entre dois pontos.
static func bolt(par: Node, a: Vector3, b: Vector3, c: Color, w: float, dur: float) -> void:
	var cam := par.get_viewport().get_camera_3d(); var d := b - a; if cam == null or d.length() < .1: return
	var m := mat(BOLT, c, Color.BLACK, 1.0, 1.6)
	for i in 2:
		var n := quad(par, m); var y := d.normalized().cross(cam.global_position - (a + b) / 2).normalized(); if i: y = y.rotated(d.normalized(), PI / 2)
		n.global_transform = Transform3D(Basis(d / 2, y * w, d.normalized().cross(y)), (a + b) / 2); var t := n.create_tween(); t.tween_method(_par("power", m), 1.6, 0.0, dur); t.tween_callback(n.queue_free)
## Partículas: `o` ajusta qualquer propriedade do CPUParticles3D.
static func motes(par: Node, at: Vector3, c: Color, amount: int, size: Vector2, o := {}, kind := 1) -> CPUParticles3D:
	var q := CPUParticles3D.new(); var qm := QuadMesh.new(); qm.size = size; q.mesh = qm; q.amount = maxi(4, amount / 2 if low() else amount); q.one_shot = true; q.explosiveness = .9; q.lifetime = 1.0; q.direction = Vector3.UP; q.spread = 180; q.initial_velocity_min = 1; q.initial_velocity_max = 4; q.gravity = Vector3(0, -1, 0); q.damping_min = 1; q.damping_max = 2; q.scale_amount_min = .4; q.scale_amount_max = 1.3; q.angle_max = 360; q.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; q.emission_sphere_radius = .2; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.material_override = Fx.ash_mat(kind)
	var g := Gradient.new(); g.set_color(0, Color(c.r * 1.8 + .3, c.g * 1.8 + .3, c.b * 1.8 + .3, 1) if kind == 1 else c); g.set_color(1, Color(c, 0)); q.color_ramp = g; for k in o: q.set(k, o[k])
	par.add_child(q); q.global_position = at; q.emitting = true; if q.one_shot: q.create_tween().tween_callback(q.queue_free).set_delay(q.lifetime * 2 + .3)
	return q
## Corrente de elos de ferro em brasa.
static func chain(par: Node, c: Color) -> MultiMeshInstance3D:
	if _link == null: _link = TorusMesh.new(); _link.inner_radius = .021; _link.outer_radius = .042; _link.rings = 12; _link.ring_segments = 6
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = _link; mm.instance_count = 220; mm.visible_instance_count = 0; var n := MultiMeshInstance3D.new(); n.multimesh = mm; var m := StandardMaterial3D.new(); m.albedo_color = Color(.20, .18, .24); m.metallic = .35; m.roughness = .35; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = .16; n.material_override = m; n.custom_aabb = AABB(Vector3.ONE * -40, Vector3.ONE * 80); n.top_level = true; n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; par.add_child(n); return n
static func lay(n: MultiMeshInstance3D, a: Vector3, b: Vector3, sag: float, twist: float) -> void:
	var L := a.distance_to(b); var k := mini(220, int(L / .066)); n.multimesh.visible_instance_count = k; if k < 2: return
	var s := (b - a).normalized().cross(Vector3.UP).normalized()
	for i in k:
		var f := float(i) / k; var f2 := f + 1.0 / k; var w := func(v: float) -> Vector3: return a.lerp(b, v) + Vector3.DOWN * sag * sin(PI * v) + s * sin(v * 15 - twist * 3) * .05 * sin(PI * v)
		var p: Vector3 = w.call(f); var d: Vector3 = (w.call(f2) - p).normalized(); var x := d.cross(Vector3.UP).normalized().rotated(d, twist + (PI / 2 if i % 2 else 0.0)); n.multimesh.set_instance_transform(i, Transform3D(Basis(x, d.cross(x), d * 1.55), p))
## Uma amostra minúscula no carregamento: a placa compila o shader antes da luta.
static func warm(cam: Node3D) -> void:
	for md in [FLAME, SHELL]: var n := quad(cam, mat(md, Color(.02, .02, .02), Color.BLACK, 1.0, .01)); n.position = Vector3(0, 0, -2); n.scale = Vector3.ONE * .01; n.create_tween().tween_callback(n.queue_free).set_delay(.6)

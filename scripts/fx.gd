extends Node
## Efeitos reaproveitados (pool): faíscas, ondas, brilhos, clarões, números, rastros.

var root: Node3D
var sparks: Array[CPUParticles3D] = []
var rings: Array[MeshInstance3D] = []
var lights: Array[OmniLight3D] = []
var labels: Array[Label3D] = []
var beams: Array[MeshInstance3D] = []
var idx := { s = 0, r = 0, l = 0, t = 0, b = 0 }
var tw := {}
var shake := 0.0
var hitstop := 0.0

## Chamado por cada fase: recria o pool dentro dela, para morrer junto.
func attach(parent: Node3D) -> void:
	root = Node3D.new(); root.name = "Fx"; parent.add_child(root)
	jets.clear(); tracers.clear(); holes.clear(); shells.clear(); sparks.clear(); puffs.clear(); pi = 0; rings.clear(); lights.clear(); labels.clear(); beams.clear(); tw.clear(); shake = 0; hitstop = 0; Engine.time_scale = 1.0
	var pm := QuadMesh.new(); pm.size = Vector2(0.16, 0.16)
	var mt := Mats.shader("ring", { mode = 3, color = Color.WHITE, power = 2.0 })
	for i in 20:
		var p := CPUParticles3D.new(); p.mesh = pm; p.emitting = false; p.one_shot = true; p.explosiveness = 0.95; p.amount = 18; p.lifetime = 0.55
		p.direction = Vector3.UP; p.spread = 180; p.gravity = Vector3(0, -3, 0); p.initial_velocity_min = 2; p.initial_velocity_max = 7; p.damping_min = 3; p.damping_max = 6
		var c := Curve.new(); c.add_point(Vector2(0, 1)); c.add_point(Vector2(1, 0)); p.scale_amount_curve = c; p.scale_amount_min = 0.6; p.scale_amount_max = 1.5
		var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true; m.albedo_texture = _dot(); m.vertex_color_use_as_albedo = true; p.material_override = m
		root.add_child(p); sparks.append(p)
	for i in 16:
		var r := Mats.mesh(Mats.plane(), mt.duplicate(), Vector3.ZERO, root); r.visible = false; r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; rings.append(r)
	for i in 4:
		var l := Mats.omni(Color.WHITE, 0, 6, Vector3.ZERO, root); l.visible = false; lights.append(l)
	for i in 14:
		var t := Label3D.new(); t.font = load("res://assets/fonts/Rajdhani-Bold.ttf"); t.font_size = 64; t.outline_size = 14; t.pixel_size = 0.005; t.billboard = BaseMaterial3D.BILLBOARD_ENABLED; t.no_depth_test = true; t.visible = false; root.add_child(t); labels.append(t)
	var bm := BoxMesh.new(); bm.size = Vector3(1, 1, 1)
	for i in 16:
		var b := Mats.mesh(bm, StandardMaterial3D.new(), Vector3.ZERO, root); var m: StandardMaterial3D = b.material_override
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; b.visible = false; b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; beams.append(b)

static var _dt: GradientTexture2D
func _dot() -> GradientTexture2D:
	if _dt == null:
		var g := Gradient.new(); g.set_color(0, Color.WHITE); g.set_color(1, Color(1, 1, 1, 0)); _dt = GradientTexture2D.new(); _dt.gradient = g; _dt.width = 32; _dt.height = 32
		_dt.fill = GradientTexture2D.FILL_RADIAL; _dt.fill_from = Vector2(0.5, 0.5); _dt.fill_to = Vector2(0.5, 0)
	return _dt

func ok() -> bool: return is_instance_valid(root) and root.is_inside_tree()

func _tween(o: Node) -> Tween:
	if tw.has(o) and tw[o] and tw[o].is_valid(): tw[o].kill()
	var t := o.create_tween(); tw[o] = t; return t

func _next(k: String, a: Array):
	idx[k] = (idx[k] + 1) % a.size(); return a[idx[k]]

func spark(pos: Vector3, c: Color, size := 1.0, up := 0.0) -> void:
	if not ok(): return
	var p: CPUParticles3D = _next("s", sparks); p.global_position = pos; p.color = Color(c.r * 2.2, c.g * 2.2, c.b * 2.2); p.scale_amount_min = .6 * clampf(size, .3, 1); p.scale_amount_max = 1.5 * clampf(size, .3, 1); p.initial_velocity_min = 1.5 * size; p.initial_velocity_max = 7.0 * size; p.gravity = Vector3(0, -3.0 + up * 8.0, 0); p.direction = Vector3.UP; p.spread = 180
	p.reset_physics_interpolation(); p.restart(); p.emitting = true

## Jato dirigido: faíscas que saem de um impacto.
var jets: Array[CPUParticles3D] = []
var ji := 0
func jet(pos: Vector3, d: Vector3, c: Color, size := 1.0, open := 26.0) -> void:
	if not ok(): return
	if jets.size() < 10: # riscos finos que voam de ponta
		var q := CPUParticles3D.new(); var b := BoxMesh.new(); b.size = Vector3(.006, .085, .006); q.mesh = b; q.one_shot = true; q.emitting = false; q.explosiveness = .96; q.amount = 9 if Game.opt.quality == 0 else 16; q.lifetime = .38; q.particle_flag_align_y = true; q.damping_min = 4; q.damping_max = 9; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var v := Curve.new(); v.add_point(Vector2(0, 1)); v.add_point(Vector2(1, 0)); q.scale_amount_curve = v
		var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.vertex_color_use_as_albedo = true; q.material_override = m; root.add_child(q); jets.append(q); ji = jets.size() - 1
	else: ji = (ji + 1) % jets.size()
	var p := jets[ji]; p.global_position = pos; p.color = Color(c.r * 2.2, c.g * 2.2, c.b * 2.2); p.scale_amount_min = .4 * size; p.scale_amount_max = 1.5 * size; p.initial_velocity_min = 2.0 * size + 1.0; p.initial_velocity_max = 11.0 * size + 1.5; p.gravity = Vector3(0, -8, 0); p.direction = d; p.spread = open; p.reset_physics_interpolation(); p.restart(); p.emitting = true

# ---- a bala: rastro, furo, estouro, cápsula
var tracers: Array = []
var holes: Array = []
var shells: Array = []
var ti := 0
var hi := 0
var ci := 0
func _sfxq(mode: int, par: Node, me: Mesh) -> Array:
	var m := Soulfx.mat(mode, Color.WHITE); var n := Mats.mesh(me, m, Vector3.ZERO, par); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; n.visible = false; return [n, m]
## Bala visível: um risco branco que cruza o ar e deixa um fio de fumaça.
func tracer(a: Vector3, b: Vector3, c: Color, w := .05) -> void:
	var cam := get_viewport().get_camera_3d(); var d := b - a; var L := d.length(); if not ok() or cam == null or L < .5: return
	if tracers.size() < 18: tracers.append(_sfxq(9, root, Mats.quad())); ti = tracers.size() - 1
	else: ti = (ti + 1) % tracers.size()
	var n: MeshInstance3D = tracers[ti][0]; var m: ShaderMaterial = tracers[ti][1]; var x := d / L; var y := x.cross(cam.global_position - (a + b) / 2).normalized(); if y.length() < .5: return
	n.global_transform = Transform3D(Basis(d / 2, y * w, x.cross(y)), (a + b) / 2); m.set_shader_parameter("c1", c); m.set_shader_parameter("c2", c.lerp(Color(.6, .68, .8), .6) * .5); m.set_shader_parameter("seed", randf() * 9); m.set_shader_parameter("prog", .25); n.visible = true
	var t := _tween(n); t.tween_method(func(v): m.set_shader_parameter("prog", v), .25, 1.0, clampf(L / 130.0, .035, .16)); t.tween_method(func(v): m.set_shader_parameter("prog", v), 1.01, 2.0, .34); t.tween_callback(n.hide)
## Furo na parede: borda em brasa que esfria, lascas e poeira.
func hole(at: Vector3, nm: Vector3, c: Color, size := .11, full := true) -> void:
	if not ok(): return
	var cap := 16 if Game.opt.quality == 0 else 32
	if holes.size() < cap: holes.append(_sfxq(10, root, Mats.quad())); hi = holes.size() - 1
	else: hi = (hi + 1) % holes.size()
	var n: MeshInstance3D = holes[hi][0]; var m: ShaderMaterial = holes[hi][1]; var u := nm.cross(Vector3.UP if absf(nm.y) < .9 else Vector3.RIGHT).normalized(); var s := size * randf_range(.8, 1.25); n.global_transform = Transform3D(Basis(u, nm.cross(u), nm).rotated(nm, randf() * TAU) * s, at + nm * (.006 + .0006 * (hi % 8))); n.visible = true; m.set_shader_parameter("c1", c); m.set_shader_parameter("seed", randf() * 9); m.set_shader_parameter("power", 1.0)
	var t := _tween(n); t.tween_method(func(v): m.set_shader_parameter("prog", v), 0.0, 1.0, .9); t.tween_interval(9); t.tween_method(func(v): m.set_shader_parameter("power", v), 1.0, 0.0, 1.5); t.tween_callback(n.hide)
	if full: jet(at + nm * .03, nm, Color(1, .72, .4), .55, 42); Soulfx.face(root, Soulfx.SMOKE, at + nm * .12, Color(.26, .25, .25), Color(.10, .10, .10), .26, .7, 2.1, randf() * TAU)
## Estouro de luz na pele do fantasma e ectoplasma que espirra por trás.
func burst(at: Vector3, d: Vector3, c: Color, size: float, dur := .16) -> void:
	if not ok(): return
	var cam := get_viewport().get_camera_3d(); var m := Soulfx.mat(11, c, Color.BLACK, .15, 1.3); var n := Soulfx.quad(root, m); n.global_position = at - d * .12; if cam: n.global_basis = cam.global_basis.rotated(cam.global_basis.z, randf() * TAU)
	n.scale = Vector3.ONE * size; var t := n.create_tween(); t.tween_method(func(v): m.set_shader_parameter("prog", v), .15, 1.0, dur).set_ease(Tween.EASE_OUT); t.tween_callback(n.queue_free)
## Garras riscam a visão.
func claw(c: Color) -> void:
	var cam := get_viewport().get_camera_3d(); if cam == null: return
	var n := Soulfx.face(cam, Soulfx.CLAW, cam.global_position - cam.global_basis.z * .55 + cam.global_basis.x * randf_range(-.08, .08), c.lerp(Color(1, .12, .08), .7), Color.BLACK, .36, .55, 1.08, randf_range(-.5, .5) + (PI if randf() < .5 else 0.0)); n.layers = 1 << 11; (n.material_override as ShaderMaterial).render_priority = 20
## Lâmina de vento do golpe: meia-lua que varre à frente.
func sweep(at: Vector3, yaw: float, c: Color, r: float, ang: float, tilt := 0.0, rev := false) -> void:
	if not ok(): return
	var n := Node3D.new(); root.add_child(n); n.global_position = at; n.rotation = Vector3(0, yaw + PI, tilt); if rev: n.scale.x = -1
	for i in (1 if Soulfx.low() else 2): var a := Soulfx.arc(n, c, r * (1 - .16 * i), r * .42, ang); a.position.y = -.16 * i; var m: ShaderMaterial = a.material_override; var t := a.create_tween(); t.tween_interval(.03 * i + .001); t.tween_method(func(v): m.set_shader_parameter("prog", v), .05, 1.0, .24).set_ease(Tween.EASE_OUT); t.tween_method(func(v): m.set_shader_parameter("power", v), 1.6, 0.0, .12)
	n.create_tween().tween_callback(n.queue_free).set_delay(.6)
## Aparição: a névoa corre de todos os lados para um ponto e vira corpo.
func arrive(at: Vector3, c: Color, h: float, floor_up := false) -> void:
	if not ok(): return
	var mid := at + Vector3.UP * h * .5; var low := Soulfx.low(); flash(mid, c, 3.5, 7, 1.0); sigil(at, c, 1.35, 1.5, 1.0)
	if floor_up: Soulfx.crack(root, at, c, 1.9, 2.4); motes_up(at, c, 1.3, .8)
	for i in (5 if low else 9):
		var a := TAU * i / 9 + randf(); var o := Vector3(cos(a) * randf_range(1.4, 2.4), randf_range(-.4, .5) * h, sin(a) * randf_range(1.4, 2.4)); var s := Soulfx.face(root, Soulfx.SMOKE, mid + o, c.lerp(Color(.55, .62, .75), .5) * .55, c * .25, randf_range(.45, .8), 1.05, .55, randf() * TAU); var t := s.create_tween().set_parallel(); t.tween_property(s, "global_position", mid + o.rotated(Vector3.UP, 1.3) * .12, .95).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	var w := create_tween(); var rt := root; w.tween_interval(.60); w.tween_callback(func(): if is_instance_valid(rt) and rt == root: Soulfx.shell(root, mid, c, h * .7, .45); burst(mid, Vector3.ZERO, c, h * .55, .22))
## Feixes de luz que descem do alto. Devolve [nó, material]: quem chama controla `prog` e `power`.
func rays(at: Vector3, c: Color, w: float, h: float, par: Node = null) -> Array:
	var m := Soulfx.mat(12, c, Color.BLACK, 0.0, 0.0); m.set_shader_parameter("upright", true); var n := Soulfx.quad(par if par else root, m); n.scale = Vector3(w, h / 2, 1); n.global_position = at + Vector3.UP * h / 2; n.extra_cull_margin = 4; return [n, m]
## A alma liberta: a silhueta de luz se solta do corpo, cresce e sobe.
func ascend(src: SpectreModel, at: Vector3) -> void:
	var low := Soulfx.low(); motes_up(at, Color(1, .82, .42), 2.2)
	for i in (1 if low else 2):
		var g := afterimage(src, Color(1, .86, .5), 1.9 + i * .3); if g == null: return
		var mt: StandardMaterial3D = g.material_override; mt.albedo_color = Color(1, .80, .42, .34 - .14 * i); var w := g.create_tween().set_parallel(); var y := g.global_position; w.tween_property(g, "global_position", y + Vector3.UP * (2.6 + .7 * i), 2.1 + i * .3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD); w.tween_property(g, "scale", g.scale * Vector3(.72 + .5 * i, 1.28, .72 + .5 * i), 2.1)
func motes_up(at: Vector3, c: Color, dur: float, r := .7) -> CPUParticles3D:
	return Soulfx.motes(root, at, c, 60, Vector2(.045, .045), { lifetime = dur, explosiveness = .25, emission_sphere_radius = r, spread = 24.0, initial_velocity_min = .5, initial_velocity_max = 2.4, gravity = Vector3(0, .9, 0), damping_min = .2, damping_max = .6, tangential_accel_min = -1.5, tangential_accel_max = 1.5 })
## Riscos que passam pelos lados do rosto: velocidade.
func rush(c: Color, n := 12, far := 7.0) -> void:
	var cam := get_viewport().get_camera_3d(); if cam == null: return
	var b := cam.global_basis
	for i in n: var a := TAU * i / n + randf() * .5; var r := (b.x * cos(a) * 1.25 + b.y * sin(a) * .8) * randf_range(.7, 1.5); tracer(cam.global_position - b.z * far * randf_range(.7, 1.0) + r * 1.3, cam.global_position + b.z * .3 + r, c, randf_range(.015, .035))
## Cápsula ou pente: cai, quica e fica um pouco no chão.
static var _shell: Array = []
func shell(at: Vector3, v: Vector3, kind: int, floor_y: float, b := Basis.IDENTITY) -> void:
	if not ok(): return
	if _shell.is_empty():
		var c := CylinderMesh.new(); c.top_radius = .0062; c.bottom_radius = .0066; c.height = .024; c.radial_segments = 8; c.rings = 1; var g := CylinderMesh.new(); g.top_radius = .013; g.bottom_radius = .0135; g.height = .055; g.radial_segments = 10; g.rings = 1; var k := BoxMesh.new(); k.size = Vector3(.026, .13, .044); _shell = [[c, Mats.solid(Color(.80, .62, .28), .3, .8)], [g, Mats.solid(Color(.62, .10, .07), .5, .1)], [k, Mats.solid(Color(.20, .21, .24), .4, .7)]]
	var q := {}; if shells.size() < 14: q.n = Mats.mesh(_shell[0][0], null, Vector3.ZERO, root); q.n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; shells.append(q)
	else: ci = (ci + 1) % shells.size(); q = shells[ci]
	var n: MeshInstance3D = q.n; n.mesh = _shell[kind][0]; n.material_override = _shell[kind][1]; n.visible = true; n.global_transform = Transform3D(b, at); q.v = v; q.w = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * (4.0 if kind == 2 else 17.0); q.t = 0.0; q.y = floor_y + [.007, .014, .02][kind]; q.b = 0
func _shells(dt: float) -> void:
	for q in shells:
		var n: MeshInstance3D = q.n; if not n.visible: continue
		q.t += dt; if q.t > 7: n.visible = false; continue
		if q.b > 3: continue
		q.v.y -= 9.8 * dt; n.global_position += q.v * dt; var w: Vector3 = q.w; if w.length() > .2: n.global_basis = n.global_basis.rotated(w.normalized(), w.length() * dt)
		if n.global_position.y < q.y:
			n.global_position.y = q.y; q.b += 1; q.v = Vector3(q.v.x * .5, -q.v.y * .36, q.v.z * .5); q.w *= .5; if q.b == 1: Sfx.at("shell", n.global_position, .5, randf_range(.9, 1.15))
			if q.b > 3: n.global_basis = Basis(Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized(), PI / 2)

## Clarão do disparo: estrela irregular que dura um piscar.
var mzl: Sprite3D
static var _star_tx: ImageTexture
func muzzle(pos: Vector3, c: Color, size: float) -> void:
	if not ok(): return
	if _star_tx == null:
		var im := Image.create(96, 96, false, Image.FORMAT_RGBA8)
		for y in 96:
			for x in 96:
				var v := Vector2(x - 47.5, y - 47.5) / 47.5; var l := v.length(); var a := v.angle(); var arm := .22 + .62 * pow(absf(cos(a * 2.5 + .4)), 7.0) + .30 * pow(absf(sin(a * 3.5)), 9.0)
				var k := pow(clampf(1 - l / arm, 0, 1), 1.3); im.set_pixel(x, y, Color(1, lerpf(.62, 1, k), lerpf(.25, 1, k * k), minf(1, k * 1.8)))
		_star_tx = ImageTexture.create_from_image(im)
	if not is_instance_valid(mzl): mzl = Sprite3D.new(); mzl.texture = _star_tx; mzl.shaded = false; mzl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(mzl)
	var cm := get_viewport().get_camera_3d(); if cm: mzl.global_basis = cm.global_basis.rotated(cm.global_basis.z, randf() * TAU)
	mzl.global_position = pos; mzl.pixel_size = size / 48.0 * randf_range(.85, 1.2); mzl.modulate = Color(c.lightened(.35), 1); mzl.visible = true; mzl.reset_physics_interpolation(); var t := _tween(mzl); t.tween_interval(.04); t.tween_property(mzl, "modulate:a", 0.0, .05); t.tween_callback(mzl.hide)

func ring(pos: Vector3, c: Color, radius: float, dur := 0.5, power := 1.0) -> void:
	if not ok(): return
	var r: MeshInstance3D = _next("r", rings); var m: ShaderMaterial = r.material_override
	_ring_set(r, pos, radius, 0, c, power); m.set_shader_parameter("prog", 0.02)
	var t := _tween(r); t.set_parallel(); t.tween_method(func(v): m.set_shader_parameter("prog", v), 0.02, 1.0, dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_method(func(v): m.set_shader_parameter("power", v), power, 0.0, dur).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(r.hide)

## Aviso de ataque no chão. Enche até o momento do golpe.
func warn(pos: Vector3, radius: float, dur: float, c := Color("ff3d3d"), ang := 0.0, yaw := 0.0) -> void:
	if not ok(): return
	var r: MeshInstance3D = _next("r", rings); var m: ShaderMaterial = r.material_override
	_ring_set(r, pos, radius, 2 if ang > 0 else 1, c, 1.0); r.rotation.y = yaw; m.set_shader_parameter("half_ang", ang)
	var t := _tween(r); t.tween_method(func(v): m.set_shader_parameter("prog", v), 0.0, 1.0, dur); t.tween_method(func(v): m.set_shader_parameter("power", v), 2.5, 0.0, 0.18); t.tween_callback(r.hide)

func _ring_set(r: MeshInstance3D, pos: Vector3, radius: float, mode: int, c: Color, power: float) -> void:
	r.rotation = Vector3.ZERO; r.global_position = Vector3(pos.x, pos.y + 0.06 + 0.004 * idx.r, pos.z); r.scale = Vector3(radius, 1, radius); r.visible = true; r.reset_physics_interpolation()
	var m: ShaderMaterial = r.material_override; m.set_shader_parameter("mode", mode); m.set_shader_parameter("color", c); m.set_shader_parameter("power", power)

func flash(pos: Vector3, c: Color, e := 4.0, r := 6.0, dur := 0.15) -> void:
	if not ok(): return
	var l: OmniLight3D = _next("l", lights); l.global_position = pos; l.reset_physics_interpolation(); l.light_color = c; l.omni_range = r; l.light_energy = e; l.visible = true
	var t := _tween(l); t.tween_property(l, "light_energy", 0.0, dur); t.tween_callback(l.hide)

## Círculo ritual no chão, que se desenha e some.
func sigil(pos: Vector3, c: Color, r: float, dur: float, power := 1.3) -> void:
	if not ok(): return
	var m: MeshInstance3D = _next("r", rings); var mt: ShaderMaterial = m.material_override; _ring_set(m, pos, r, 5, c, power); mt.set_shader_parameter("prog", 0.0)
	var t := _tween(m); t.tween_method(func(v): mt.set_shader_parameter("prog", v), 0.0, 1.05, minf(.45, dur * .4)); t.tween_interval(maxf(.01, dur - .8)); t.tween_method(func(v): mt.set_shader_parameter("power", v), power, 0.0, .35); t.tween_callback(m.hide)

## Coluna de luz que desce do teto.
func pillar(pos: Vector3, c: Color, w: float, ht: float, dur: float) -> void:
	if not ok(): return
	var n := Node3D.new(); root.add_child(n); n.global_position = pos; var mt := Mats.shader("ring", { mode = 6, color = c, power = 1.6 })
	for i in 3: var q := Mats.mesh(Mats.quad(), mt, Vector3(0, ht / 2, 0), n); q.scale = Vector3(w, ht / 2, 1); q.rotation.y = PI * i / 3; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var t := n.create_tween(); n.scale = Vector3(.05, 1, .05); t.tween_property(n, "scale", Vector3.ONE, .14); t.tween_interval(maxf(.01, dur - .5)); t.tween_method(func(v): mt.set_shader_parameter("power", v), 1.6, 0.0, .36); t.tween_callback(n.queue_free)

## Corpo que vira cinzas: flocos cinzentos que sobem e caem, brasas, e um montinho que fica no chão.
func ash(pos: Vector3, h: float, _y: float, floor_y: float) -> void:
	if not ok(): return
	var low: bool = Game.opt.quality == 0
	for e in 2:
		var q := CPUParticles3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(.045, .030) if e == 0 else Vector2(.035, .035); q.mesh = qm; q.one_shot = true; q.explosiveness = .12; q.amount = ([150, 60] if low else [280, 110])[e]; q.lifetime = 2.8 if e == 0 else 1.9; q.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; q.emission_box_extents = Vector3(.42, h * .46, .36)
		q.direction = Vector3.UP; q.spread = 70; q.initial_velocity_min = .15; q.initial_velocity_max = 1.1 + e * .9; q.gravity = Vector3(0, -.55 if e == 0 else 1.1, 0); q.tangential_accel_min = .6; q.tangential_accel_max = 2.2; q.radial_accel_min = -1.0; q.radial_accel_max = .2; q.damping_min = .4; q.damping_max = 1.0; q.angle_min = 0; q.angle_max = 360; q.angular_velocity_min = -220; q.angular_velocity_max = 220; q.scale_amount_min = .5; q.scale_amount_max = 1.7
		var g := Gradient.new(); g.set_color(0, Color(1.0, .55, .2, 1) if e == 0 else Color(2.4, 1.3, .4, 1)); g.add_point(.12, Color(.46, .45, .45, .95) if e == 0 else Color(2.0, .7, .15, 1)); g.set_color(g.get_point_count() - 1, Color(.30, .29, .29, 0) if e == 0 else Color(.6, .08, .02, 0)); q.color_ramp = g; q.material_override = ash_mat(e)
		root.add_child(q); q.global_position = pos + Vector3.UP * h * .5; q.emitting = true; q.create_tween().tween_callback(q.queue_free).set_delay(6)
	var m := Mats.sphere(1, Mats.solid(Color(.20, .19, .185), 1.0), Vector3.ZERO, root); m.global_position = Vector3(pos.x, floor_y, pos.z); m.scale = Vector3(.1, .01, .1); m.reset_physics_interpolation(); var t := m.create_tween(); t.tween_property(m, "scale", Vector3(.46, .085, .40), 1.8).set_delay(.5); t.tween_interval(9); t.tween_property(m, "scale:y", .001, 1.5); t.tween_callback(m.queue_free)
## Lufada de cinzas e brasas arrancada por um tiro: sai na direção do impacto e cai devagar.
func cinders(pos: Vector3, d: Vector3, k: float, r := .5) -> void:
	if not ok(): return
	if puffs.is_empty():
		for i in 18:
			var e := i % 3; var q := CPUParticles3D.new(); var qm := QuadMesh.new(); qm.size = [Vector2(.085, .060), Vector2(.03, .03), Vector2(.55, .55)][e]; q.mesh = qm; q.one_shot = true; q.emitting = false; q.explosiveness = .92; q.amount = ([30, 8, 6] if Game.opt.quality == 0 else [64, 16, 11])[e]; q.lifetime = [1.7, .7, 1.0][e]; q.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			q.spread = 48; q.gravity = Vector3(0, -1.1 if e == 0 else .6, 0); q.damping_min = 2.2; q.damping_max = 4.0; q.angle_max = 360; q.angular_velocity_min = -260; q.angular_velocity_max = 260; q.scale_amount_min = .35 if e == 0 else .5; q.scale_amount_max = 1.25; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var g := Gradient.new(); g.set_color(0, Color(.75, .38, .18, 1) if e == 0 else Color(2.4, 1.3, .4, 1)); g.add_point(.10, Color(.66, .64, .63, 1) if e == 0 else Color(2.0, .7, .15, 1)); g.set_color(2, Color(.32, .31, .31, 0) if e == 0 else Color(.6, .08, .02, 0)); if e == 2: g.set_color(0, Color(.50, .48, .47, .75)); g.set_color(1, Color(.40, .39, .39, .60)); g.set_color(2, Color(.25, .25, .26, 0))
			q.color_ramp = g; q.material_override = ash_mat(e); root.add_child(q); puffs.append(q)
	for e in 3:
		var q: CPUParticles3D = puffs[pi + e]; q.global_position = pos; q.emission_sphere_radius = r * .5; q.direction = (d * .75 + Vector3.UP * .45).normalized() if d != Vector3.ZERO else Vector3.UP; q.initial_velocity_min = .8 * k * (.4 if e == 2 else 1.0); q.initial_velocity_max = 4.2 * k * (.4 if e == 2 else 1.0); q.reset_physics_interpolation(); q.restart(); q.emitting = true
	pi = (pi + 3) % puffs.size()
var puffs: Array[CPUParticles3D] = []
var pi := 0
## Floco de cinza: pedaço irregular de papel queimado, claro na borda.
static var _fk: ImageTexture
func _flake() -> ImageTexture:
	if _fk == null:
		var nz := FastNoiseLite.new(); nz.seed = 7; nz.frequency = .09; var im := Image.create(32, 32, true, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32: var l := Vector2(x - 15.5, y - 15.5).length() / 15.5; var k := .88 + nz.get_noise_2d(x, y) * .75 - l; im.set_pixel(x, y, Color(Color.WHITE * (1.0 - .45 * smoothstep(.05, .35, k)), smoothstep(0, .10, k)))
		im.generate_mipmaps(); _fk = ImageTexture.create_from_image(im)
	return _fk
var _am := []
func ash_mat(e: int) -> StandardMaterial3D:
	if _am.is_empty():
		for i in 3:
			var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if i == 1 else BaseMaterial3D.BLEND_MODE_MIX; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.billboard_keep_scale = true; m.vertex_color_use_as_albedo = true; m.albedo_texture = _dot() if i else _flake()
			_am.append(m)
	return _am[e]

## Pedaços do chão que sobem girando em volta de alguém preso no ar.
func debris(o: Node3D, dur: float) -> void:
	if not ok(): return
	var n := Node3D.new(); root.add_child(n); n.global_position = o.global_position; var m := Mats.solid(Color(.16, .12, .10))
	for i in 12: var a := TAU * i / 12 + randf(); var d := randf_range(.8, 1.9); var b := Mats.box(Vector3(randf_range(.05, .17), randf_range(.04, .12), randf_range(.05, .2)), m, Vector3(cos(a) * d, .05, sin(a) * d), n); b.rotation = Vector3(randf(), randf(), randf()) * 6; var w := b.create_tween(); w.tween_property(b, "position:y", randf_range(.6, 2.6), randf_range(.7, 1.4)).set_trans(Tween.TRANS_SINE); w.parallel().tween_property(b, "rotation", b.rotation + Vector3(3, 4, 2), 1.4); w.tween_interval(maxf(.01, dur - 1.4)); w.tween_property(b, "position:y", .03, .28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	var t := n.create_tween(); t.tween_property(n, "rotation:y", 1.6, dur); t.tween_interval(.9); t.tween_callback(n.queue_free)

func number(pos: Vector3, txt: String, c: Color, size := 1.0) -> void:
	if not ok(): return
	var l: Label3D = _next("t", labels); l.text = txt; l.modulate = c; l.outline_modulate = Color(0, 0, 0, 0.8); l.global_position = pos + Vector3(randf_range(-.3, .3), randf_range(0, .3), 0); var cm := get_viewport().get_camera_3d(); if cm: size *= clampf(cm.global_position.distance_to(pos) / 6.0, .8, 3.0)
	l.scale = Vector3.ONE * size * 1.5; l.visible = true; l.reset_physics_interpolation()
	var t := _tween(l); t.set_parallel(); t.tween_property(l, "scale", Vector3.ONE * size, 0.12); t.tween_property(l, "position:y", l.position.y + 0.9, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(l, "modulate:a", 0.0, 0.3).set_delay(0.4); t.tween_property(l, "outline_modulate:a", 0.0, 0.3).set_delay(0.4); t.chain().tween_callback(l.hide)

func beam(a: Vector3, b: Vector3, c: Color, w := 0.06, dur := 0.09) -> void:
	if not ok() or a.distance_to(b) < 0.2: return
	var m: MeshInstance3D = _next("b", beams); var mt: StandardMaterial3D = m.material_override; mt.albedo_color = Color(c.r * 1.8, c.g * 1.8, c.b * 1.8, 1)
	m.visible = true; m.global_position = (a + b) * 0.5; var d := (b - a).normalized(); m.look_at(b, Vector3.RIGHT if absf(d.y) > 0.98 else Vector3.UP); m.scale = Vector3(w, w, a.distance_to(b)); m.reset_physics_interpolation()
	var t := _tween(m); t.set_parallel(); t.tween_property(m, "scale:x", 0.005, dur); t.tween_property(m, "scale:y", 0.005, dur); t.tween_property(mt, "albedo_color:a", 0.0, dur); t.chain().tween_callback(m.hide)

## Cópia congelada da silhueta, que some. Usada no rastro do Observador.
var _after := 0
func afterimage(src: SpectreModel, c: Color, dur: float) -> MeshInstance3D:
	if not ok() or _after > 5: return null
	var mi: MeshInstance3D = src.skel.find_children("*", "MeshInstance3D", true, false)[0] if src.skel.find_children("*", "MeshInstance3D", true, false) else src.find_children("*", "MeshInstance3D", true, false)[0]
	var m := mi.bake_mesh_from_current_skeleton_pose(); if m == null: return null
	var mt := StandardMaterial3D.new(); mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.albedo_color = Color(c, .22); mt.no_depth_test = false
	var g := Mats.mesh(m, mt, Vector3.ZERO, root); g.global_transform = mi.global_transform; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _after += 1; g.tree_exited.connect(func(): _after -= 1)
	var t := g.create_tween(); t.tween_property(mt, "albedo_color:a", 0.0, dur); t.tween_callback(g.queue_free); return g

## Anéis de som do grito, viajando para a frente.
func sound_ring(p: Vector3, dir: Vector3, delay: float) -> void:
	if not ok(): return
	var m := Mats.shader("ring", { mode = 0, color = Color(.75, .88, 1), prog = .9, power = .0 }); var g := Mats.mesh(Mats.quad(), m, Vector3.ZERO, root); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.global_position = p + dir * .4; g.look_at(p + dir * 3); g.scale = Vector3.ONE * .15
	var t := g.create_tween().set_parallel(); t.tween_method(func(v): m.set_shader_parameter("power", v), 1.1, 0.0, .6).set_delay(delay); t.tween_property(g, "position", g.position + dir * 7, .6).set_delay(delay); t.tween_property(g, "scale", Vector3.ONE * 3.2, .6).set_delay(delay); t.chain().tween_callback(g.queue_free)

func kick(v: float) -> void: if Game.opt.shake: shake = minf(1.0, maxf(shake, v))
func stop(d: float) -> void: hitstop = maxf(hitstop, d); Engine.time_scale = 0.08

func _process(dt: float) -> void:
	if shells: _shells(dt)
	shake = move_toward(shake, 0.0, dt * 2.6 / maxf(Engine.time_scale, 0.05))
	if hitstop > 0.0:
		hitstop -= dt / maxf(Engine.time_scale, 0.01)
		if hitstop <= 0.0: Engine.time_scale = 1.0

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
	sparks.clear(); puffs.clear(); pi = 0; rings.clear(); lights.clear(); labels.clear(); beams.clear(); tw.clear(); shake = 0; hitstop = 0; Engine.time_scale = 1.0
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
	var p: CPUParticles3D = _next("s", sparks); p.global_position = pos; p.color = Color(c.r * 2.2, c.g * 2.2, c.b * 2.2); p.scale_amount_min = .6 * clampf(size, .3, 1); p.scale_amount_max = 1.5 * clampf(size, .3, 1); p.initial_velocity_min = 1.5 * size; p.initial_velocity_max = 7.0 * size; p.gravity = Vector3(0, -3.0 + up * 8.0, 0)
	p.reset_physics_interpolation(); p.restart(); p.emitting = true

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
	shake = move_toward(shake, 0.0, dt * 2.6 / maxf(Engine.time_scale, 0.05))
	if hitstop > 0.0:
		hitstop -= dt / maxf(Engine.time_scale, 0.01)
		if hitstop <= 0.0: Engine.time_scale = 1.0

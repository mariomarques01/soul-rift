class_name Mats
## Fábrica de materiais, malhas e objetos de cenário.

static var _c := {}
static var _sh := {}
static var _scn := {}
static var _quad: QuadMesh
static var _plane: PlaneMesh

static func shader(n: String, params := {}) -> ShaderMaterial:
	if not _sh.has(n): _sh[n] = load("res://shaders/%s.gdshader" % n)
	var m := ShaderMaterial.new(); m.shader = _sh[n]
	for k in params: m.set_shader_parameter(k, params[k])
	return m

static func room(kind: int, a: Color, b: Color, wood := Color(0.13, 0.07, 0.045)) -> ShaderMaterial:
	var k := "r%d%s%s%s" % [kind, a.to_html(), b.to_html(), wood.to_html()]
	if not _c.has(k): _c[k] = shader("room", { kind = kind, a = a, b = b, wood = wood })
	return _c[k]

static func glow(c: Color, e := 2.0) -> StandardMaterial3D:
	var k := "g%s%.1f" % [c.to_html(), e]
	if not _c.has(k):
		var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(c.r * e, c.g * e, c.b * e); _c[k] = m
	return _c[k]

static func solid(c: Color, rough := 0.6, metal := 0.0) -> StandardMaterial3D:
	var k := "s%s%.1f%.1f" % [c.to_html(), rough, metal]
	if not _c.has(k):
		var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; m.metallic = metal; _c[k] = m
	return _c[k]

static func quad() -> QuadMesh:
	if _quad == null: _quad = QuadMesh.new(); _quad.size = Vector2(2, 2)
	return _quad
static func plane() -> PlaneMesh:
	if _plane == null: _plane = PlaneMesh.new(); _plane.size = Vector2(2, 2)
	return _plane

static func mesh(m: Mesh, mat: Material, pos := Vector3.ZERO, parent: Node = null) -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = m; i.material_override = mat; i.position = pos
	if parent: parent.add_child(i)
	return i

static func box(size: Vector3, mat: Material, pos: Vector3, parent: Node, solid_body := false) -> MeshInstance3D:
	var b := BoxMesh.new(); b.size = size; var i := mesh(b, mat, pos, parent)
	if solid_body: collider(size, pos, parent)
	return i

static func collider(size: Vector3, pos: Vector3, parent: Node, rot := 0.0) -> StaticBody3D:
	var s := StaticBody3D.new(); var c := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size; c.shape = sh
	s.position = pos; s.rotation.y = rot; s.add_child(c); parent.add_child(s); return s

static func sphere(r: float, mat: Material, pos: Vector3, parent: Node, h := 0.0) -> MeshInstance3D:
	var s := SphereMesh.new(); s.radius = r; s.height = h if h > 0 else r * 2; s.radial_segments = 16; s.rings = 8
	return mesh(s, mat, pos, parent)

static func cyl(r0: float, r1: float, h: float, mat: Material, pos: Vector3, parent: Node) -> MeshInstance3D:
	var c := CylinderMesh.new(); c.top_radius = r1; c.bottom_radius = r0; c.height = h; c.radial_segments = 16; c.rings = 1
	return mesh(c, mat, pos, parent)

## Superfície de revolução com barra rasgada (corpo dos fantasmas).
static func lathe(profile: PackedVector2Array, seg := 22, tatter := 0.22, seed_v := 1) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var rng := RandomNumberGenerator.new(); rng.seed = seed_v
	var off := []
	for i in seg: off.append(rng.randf_range(0.0, tatter) * (1.0 if i % 2 else 0.25))
	for j in profile.size():
		for i in seg + 1:
			var a := TAU * i / seg; var r := profile[j].x * (1.0 + 0.07 * sin(a * 5.0) * (1.0 - float(j) / profile.size()))
			var y: float = profile[j].y + (off[i % seg] if j == 0 else 0.0)
			st.add_vertex(Vector3(cos(a) * r, y, sin(a) * r))
	for j in profile.size() - 1:
		for i in seg:
			var p := j * (seg + 1) + i; var q := p + seg + 1
			for k in [p, q, p + 1, p + 1, q, q + 1]: st.add_index(k)
	st.generate_normals(); return st.commit()

## Objeto KayKit, com a cor escurecida para combinar com a mansão.
static func prop(n: String, parent: Node, pos := Vector3.ZERO, rot := 0.0, scale := 1.0, solid_body := false, tint := Color(0.42, 0.38, 0.45)) -> Node3D:
	if not _scn.has(n):
		var p := "res://assets/props/%s.gltf" % n
		_scn[n] = load(p if ResourceLoader.exists(p) else "res://assets/props/%s.glb" % n)
	var o: Node3D = _scn[n].instantiate(); o.position = pos; o.rotation.y = rot; o.scale = Vector3.ONE * scale; parent.add_child(o)
	var bb := AABB(); var first := true
	for m: MeshInstance3D in o.find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(s); var k := "p%d%s" % [src.get_instance_id(), tint.to_html()]
			if not _c.has(k):
				var d: BaseMaterial3D = src.duplicate(); d.albedo_color = tint; d.roughness = 0.85; _c[k] = d
			m.set_surface_override_material(s, _c[k])
		var t := Transform3D.IDENTITY; var q: Node = m
		while q != o: t = (q as Node3D).transform * t; q = q.get_parent()
		var ab: AABB = t * m.get_aabb(); bb = ab if first else bb.merge(ab); first = false
	if solid_body:
		var c := bb.get_center() * scale; collider(bb.size * scale, pos + c.rotated(Vector3.UP, rot), parent, rot)
	return o

static func omni(c: Color, e: float, r: float, pos: Vector3, parent: Node) -> OmniLight3D:
	var l := OmniLight3D.new(); l.light_color = c; l.light_energy = e; l.omni_range = r; l.omni_attenuation = 1.2; l.position = pos; l.light_specular = 0.3; parent.add_child(l); return l

static func environment(kind: String) -> Environment:
	var e := Environment.new(); e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.tonemap_exposure = 1.35
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.fog_enabled = true; e.fog_sky_affect = 0.25
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.008, 0.01, 0.018)
	match kind:
		"mansion": e.ambient_light_color = Color(0.5, 0.55, 0.74); e.ambient_light_energy = 1.5; e.fog_light_color = Color(0.03, 0.045, 0.08); e.fog_density = 0.022
		"bunker": e.ambient_light_color = Color(0.42, 0.52, 0.68); e.ambient_light_energy = 1.3; e.fog_light_color = Color(0.02, 0.05, 0.09); e.fog_density = 0.03
		"rift": e.ambient_light_color = Color(0.62, 0.4, 1.0); e.ambient_light_energy = 1.2; e.fog_light_color = Color(0.16, 0.05, 0.28); e.fog_density = 0.012; _sky(e, { top = Color(0.03, 0.0, 0.08), hor = Color(0.2, 0.05, 0.32), neb = Color(0.5, 0.15, 0.9), nebula = 1.0, moon = 0.0 })
		"crypt": e.ambient_light_color = Color(0.50, 0.54, 0.60); e.ambient_light_energy = 2.5; e.fog_light_color = Color(0.010, 0.022, 0.026); e.fog_density = 0.036; e.background_color = Color(.004, .008, .01)
		"church": e.ambient_light_color = Color(0.46, 0.53, 0.70); e.ambient_light_energy = 1.9; e.fog_light_color = Color(0.022, 0.032, 0.055); e.fog_density = 0.017; e.background_color = Color(.006, .009, .018)
		"grave": e.ambient_light_color = Color(0.4, 0.52, 0.75); e.ambient_light_energy = 1.3; e.fog_light_color = Color(0.06, 0.095, 0.13); e.fog_density = 0.024; _sky(e, {})
	if Game.opt.quality > 0:
		e.glow_enabled = true; e.glow_intensity = 0.55; e.glow_bloom = 0.04; e.glow_hdr_threshold = 1.0
	return e

static func _sky(e: Environment, p: Dictionary) -> void:
	var s := Sky.new(); s.sky_material = shader("sky", p); s.radiance_size = Sky.RADIANCE_SIZE_32; s.process_mode = Sky.PROCESS_MODE_QUALITY
	e.sky = s; e.background_mode = Environment.BG_SKY

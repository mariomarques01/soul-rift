class_name Tether extends MeshInstance3D
## Fios de energia entre dois pontos: telecinese, correntes de luz e raios.
var im := ImmediateMesh.new()
var mt := StandardMaterial3D.new()
var t := randf() * 9

func _init() -> void:
	mesh = im; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; top_level = true; physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; extra_cull_margin = 50
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.cull_mode = BaseMaterial3D.CULL_DISABLED; mt.vertex_color_use_as_albedo = true; material_override = mt

## `amp`: quanto os fios ondulam; `helix`: giram em volta do eixo em vez de tremer.
func link(a: Vector3, b: Vector3, c: Color, strands := 4, amp := .22, w := .035, helix := false, dt := .016, keep := false) -> void:
	t += dt; global_transform = Transform3D.IDENTITY; if not keep: im.clear_surfaces()
	var cam := get_viewport().get_camera_3d(); var d := b - a; var L := d.length()
	if cam == null or L < .05: return
	d /= L; var s := d.cross(Vector3.UP if absf(d.y) < .95 else Vector3.RIGHT).normalized(); var u := s.cross(d); var n := 18
	for k in strands:
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in n + 1:
			var f := float(i) / n; var e := sin(PI * f); var an := f * L * 2.4 - t * 9 + TAU * k / strands
			var o := (s * cos(an) + u * sin(an)) * amp * (.12 + .88 * smoothstep(0, .45, f)) if helix else (s * (sin(f * 9 + t * 7 + k * 2.1) + .5 * sin(f * 23 - t * 11 + k)) + u * (cos(f * 8 - t * 6 + k * 1.7) + .5 * sin(f * 19 + t * 13 + k * 3))) * amp * e
			var p := a + d * L * f + o; var v := (cam.global_position - p).cross(d).normalized() * w * (.35 + .65 * e) * (1.0 if k else 1.7); var col := Color(c.r, c.g, c.b, (.5 + .5 * sin(f * 30 - t * 22 + k * 2)) * .7 + .3)
			im.surface_set_color(col); im.surface_add_vertex(p - v); im.surface_set_color(col); im.surface_add_vertex(p + v)
		im.surface_end()
func clear() -> void: im.clear_surfaces()

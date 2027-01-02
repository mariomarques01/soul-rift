class_name Arenas
## Portais e névoa. O cemitério fica em graveyard.gd.

static func _mist(r: Node3D, s: float, c: Color, a: float, y := .25) -> void: var m := Mats.mesh(Mats.plane(), Mats.shader("mist", { color = c, amount = a }), Vector3(0, y, 0), r); m.scale = Vector3(s, 1, s); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func portal(root: Node3D, pos: Vector3, c: Color, size := 1.5, yaw := 0.0) -> Node3D:
	var n := Node3D.new(); n.position = pos; n.rotation.y = yaw; root.add_child(n); var m := Mats.shader("portal", { color = c, core = c.lerp(Color.WHITE, .6), open = .01 }); var q := Mats.mesh(Mats.quad(), m, Vector3(0, size * 1.05 + .1, 0), n); q.scale = Vector3(size * .85, size * 1.1, 1); Mats.omni(c, 3, 8, Vector3(0, size, .5), n)
	n.create_tween().tween_method(func(v): m.set_shader_parameter("open", v), .01, 1.0, 1.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT); var g := Mats.mesh(Mats.plane(), Mats.shader("ring", { mode = 3, color = c, power = .8 }), Vector3(0, .05, 0), n); g.scale = Vector3(2.4, 1, 2.4); return n

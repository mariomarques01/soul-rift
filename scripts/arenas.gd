class_name Arenas
## Cenários fora da mansão: a fenda do Caos e os portais. O cemitério fica em graveyard.gd.

static func rift(root: Node3D) -> Dictionary:
	var rng := RandomNumberGenerator.new(); var st := Mats.room(3, Color(.17, .11, .28), Color(.28, .18, .42)); var fl := []
	Mats.cyl(11, 14.2, 2.4, st, Vector3(0, -1.2, 0), root); Mats.cyl(2, 11, 9, st, Vector3(0, -6.9, 0), root); Mats.collider(Vector3(40, 1, 40), Vector3(0, -.5, 0), root)
	var t := TorusMesh.new(); t.inner_radius = 13.5; t.outer_radius = 13.7; Mats.mesh(t, Mats.glow(Game.COL.rift, 2.2), Vector3(0, .03, 0), root)
	for i in 7:
		var a := TAU * i / 7; var p := Vector3(cos(a) * 12.4, 0, sin(a) * 12.4); var h := rng.randf_range(2.5, 6); var o := Mats.box(Vector3(1.1, h, 1.1), st, p + Vector3.UP * h / 2, root); o.rotation = Vector3(rng.randf_range(-.15, .15), a, rng.randf_range(-.15, .15)); Mats.sphere(.2, Mats.glow(Game.COL.rift, 3), p + Vector3.UP * (h + .7), root)
	for i in 26: # destroços em órbita
		var a := rng.randf() * TAU; var d := rng.randf_range(19, 48); var b := Mats.box(Vector3(rng.randf_range(1, 5), rng.randf_range(1, 3), rng.randf_range(1, 5)), st, Vector3(cos(a) * d, rng.randf_range(-9, 15), sin(a) * d), root); b.rotation = Vector3(rng.randf() * 6, rng.randf() * 6, 0); fl.append(b)
	for n in [["armchair", 20, 4, 1], ["bed_double_A", -19, 7, -8], ["table_medium_long", 6, 8, -21], ["coffin_decorated", -9, 5, 20], ["tree_dead_large", -23, -2, 7]]: fl.append(Mats.prop(n[0], root, Vector3(n[1], n[2], n[3]), 1, 2.2))
	var l := DirectionalLight3D.new(); l.light_color = Color(.75, .5, 1); l.light_energy = .9; l.rotation = Vector3(-.9, .6, 0); root.add_child(l); Mats.omni(Game.COL.rift, 2.5, 15, Vector3(0, 5, 0), root); _mist(root, 14, Color(.4, .15, .6), .4); return { floaters = fl }

static func _mist(r: Node3D, s: float, c: Color, a: float, y := .25) -> void: var m := Mats.mesh(Mats.plane(), Mats.shader("mist", { color = c, amount = a }), Vector3(0, y, 0), r); m.scale = Vector3(s, 1, s); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func portal(root: Node3D, pos: Vector3, c: Color, size := 1.5, yaw := 0.0) -> Node3D:
	var n := Node3D.new(); n.position = pos; n.rotation.y = yaw; root.add_child(n); var m := Mats.shader("portal", { color = c, core = c.lerp(Color.WHITE, .6), open = .01 }); var q := Mats.mesh(Mats.quad(), m, Vector3(0, size * 1.05 + .1, 0), n); q.scale = Vector3(size * .85, size * 1.1, 1); Mats.omni(c, 3, 8, Vector3(0, size, .5), n)
	n.create_tween().tween_method(func(v): m.set_shader_parameter("open", v), .01, 1.0, 1.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT); var g := Mats.mesh(Mats.plane(), Mats.shader("ring", { mode = 3, color = c, power = .8 }), Vector3(0, .05, 0), n); g.scale = Vector3(2.4, 1, 2.4); return n

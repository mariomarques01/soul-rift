class_name Bride extends Foe
## Mantém distância, lança lágrimas, grita em cone e se esconde entre cópias.

var body: SpectreModel
var heart: OmniLight3D
var eyes: Array = []
var cool := 1.6
var heat := 0.0
var split := false
var side := 1.0
var yaw := 0.0
var shots := 0
const PALE := Color("b9d4ff")
const P := {
	idle = { chest = Vector3(4, 0, 0), head = Vector3(8, 0, 9), jaw = Vector3(-14, 0, 0), "arm.l" = Vector3(10, 0, 6), "fore.l" = Vector3(28, 0, 4), "hand.l" = Vector3(18, 0, 0) },
	stalk = { chest = Vector3(6, 0, 0), head = Vector3(6, 0, -12), jaw = Vector3(-14, 0, 0), "arm.l" = Vector3(-30, 0, -16), "fore.l" = Vector3(-20, 0, 0), skirt = Vector3(-6, 0, 0) },
	scream = { chest = Vector3(-20, 0, 0), head = Vector3(-26, 0, 0), jaw = Vector3(20, 0, 0), "arm.l" = Vector3(8, 0, 30), "fore.l" = Vector3(24, 0, 10), "hand.l" = Vector3(-24, 0, 0), veil = Vector3(20, 0, 0) },
	cast = { chest = Vector3(8, 0, 0), head = Vector3(4, 0, 0), jaw = Vector3(2, 0, 0), "arm.l" = Vector3(-72, 0, -12), "fore.l" = Vector3(-8, 0, 0), "hand.l" = Vector3(-30, 0, 0) },
	recover = { chest = Vector3(26, 0, 0), head = Vector3(20, 0, 14), jaw = Vector3(-4, 0, 0), "arm.l" = Vector3(0, 0, -30), "fore.l" = Vector3(-14, 0, 0) },
	seize = { chest = Vector3(-4, 0, 0), head = Vector3(6, 0, -14), jaw = Vector3(-4, 0, 0), "arm.r" = Vector3(-90, 0, 4), "fore.r" = Vector3(-4, 0, 0), "hand.r" = Vector3(-38, 0, 0), "arm.l" = Vector3(14, 0, 24), "fore.l" = Vector3(-8, 0, 0), veil = Vector3(16, 0, 0) },
	hold = { chest = Vector3(-14, 0, 0), head = Vector3(-4, 0, 22), jaw = Vector3(16, 0, 0), "arm.r" = Vector3(-116, 0, 0), "fore.r" = Vector3(-4, 0, 0), "hand.r" = Vector3(26, 0, 0), "arm.l" = Vector3(-30, 0, 44), "fore.l" = Vector3(-16, 0, 0), veil = Vector3(26, 0, 0) },
	weak = { chest = Vector3(38, 0, 0), head = Vector3(24, 10, 0), jaw = Vector3(6, 0, 0), "arm.l" = Vector3(-86, 0, -26), "fore.l" = Vector3(-62, 0, -12), "arm.r" = Vector3(-20, 0, 24) },
}
func _init() -> void:
	id = "bride"; hp_max = Game.ENTITIES.bride.hp; tint = PALE; radius = .6; height = 2.4
	body = SpectreModel.make("bride", { rim_col = PALE, rim = .5, gain = 1.0, fade_h = .06, lace = 1.0, rough = .88, wind = .6, stain = 1.0 }); body.scale = Vector3.ONE * 1.04; add_child(body); mat = body.mat
	for s in [-1, 1]: # olhos brancos acesos no fundo das órbitas
		var e := Mats.sphere(.0168, Mats.glow(Color(.85, .90, .95), 1.15), Vector3(.0367 * s, .1299, .1132), null); e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; body.attach("head", e); eyes.append(e)
	heart = Mats.omni(Color(1, .2, .35), .10, .5, Vector3(0, .26, .30), self); remove_child(heart); body.attach("chest", heart); var g := Mats.sphere(.016, Mats.glow(Color(1, .16, .3), 2.2), Vector3(0, .30, .105), null); body.attach("chest", g); heart.set_meta("gem", g); body.set_pose(P.idle)

func demo(s: String) -> void: body.set_pose(P.get(s, P.idle))

func make_copy() -> void:
	real = false; can_capture = false; hp_max = 1.0; hp = 1.0; heart.visible = false; heart.get_meta("gem").visible = false; mat.set_shader_parameter("alpha", .62); split = true; spawn_t = .4

func on_hit(_a: float, k: float) -> void:
	if state == "scream" and k >= 1.5: go("recover"); exposed = 1.5; heat = 0
	if real and not split and hp < hp_max * .62 and hp > hp_max * WEAK_AT: split = true; _illusions()

func _illusions() -> void:
	Sfx.at("teleport", global_position, .9, .8); var base := randf() * TAU; var spots := []
	for i in 3: spots.append(player.global_position + Vector3(cos(base + i * TAU / 3), 0, sin(base + i * TAU / 3)) * 5.5)
	spots.shuffle(); Fx.ring(global_position, tint, 3)
	position = spots[0]; position.y = home.y; spawn_t = .4; reset_physics_interpolation(); go("idle"); cool = 1.2
	for i in 2:
		var c := Bride.new(); get_parent().add_child(c); c.setup(mission, player, spots[i + 1]); c.home = home; c.bounds = bounds; c.position.y = home.y; c.make_copy(); c.cool = 1.0 + i * .9

func tk_pose(s: String) -> void: body.set_pose(P[s], 110); body.position.y = .2 + sin(st * 7) * .04; mat.set_shader_parameter("heat", .3)
func hand() -> Vector3: return body.skel.global_transform * body.skel.get_bone_global_pose(body.bones["hand.r"]).origin

func weak_move(dt: float) -> void:
	heat = 0; body.position.y = -.3 + sin(st * 4) * .03; body.set_pose(P.weak, 40); face(to_player(), dt); mat.set_shader_parameter("heat", 0.0)

func think(dt: float) -> void:
	cool -= dt; var d := to_player(); var dist := d.length(); var dir := d.normalized();
	body.position.y = .06 + sin(st * 1.9) * .09; body.set_pose(P.get(state, P.idle), 200.0 if state in ["scream", "cast"] else 45.0)
	match state:
		"idle", "stalk":
			face(d, dt, 6); heat = move_toward(heat, 0, dt * 2); var want := 6.5
			var mv := dir.cross(Vector3.UP) * side * 1.7 + dir * clampf(dist - want, -1, 1) * 2.4
			position += mv * speed_k * dt
			if fmod(st, 3.0) < dt: side = -side
			if cool <= 0:
				if dist < 7.5 and (shots >= 2 or randf() < .35): shots = 0; yaw = atan2(d.x, d.z); go("scream"); Fx.warn(global_position, 7.5, .95 / speed_k, Color("ff4fa8"), .5, yaw + PI); Sfx.at("charge", global_position, .8, .8)
				else: shots += 1; go("cast"); Sfx.at("charge", global_position, .5, 1.5)
		"scream":
			rotation.y = yaw; heat = minf(1, st * 1.2);
			if st > .95 / speed_k:
				Sfx.at("scream", global_position, 1.1 if real else .6); Fx.kick(.35); for i in 4: Fx.sound_ring(global_position + Vector3(0, 1.75, 0), Vector3(sin(yaw), 0, cos(yaw)), i * .07)
				if strike(7.5, .5, 21 if real else 6) and mission: mission.hud_glitch(.5); player.knock = Vector3(sin(yaw), 0, cos(yaw)) * 11; player.model.shot("thrown")
				go("recover"); exposed = 1.3 if real else 0.0
		"cast":
			face(d, dt, 8); heat = st
			if st > .45:
				for i in (3 if real else 1): mission.orb(center() + Vector3(0, .2, 0), dir.rotated(Vector3.UP, (i - 1) * .32 if real else 0.0), dmg(9 if real else 4), tint)
				go("recover")
		"recover":
			heat = move_toward(heat, 0, dt * 2)
			if st > (1.2 if exposed > 0 else .5): cool = randf_range(.9, 1.7); go("stalk")
	mat.set_shader_parameter("heat", heat * .5)

func die(c: bool) -> void:
	super(c)
	if real: # as cópias somem com a verdadeira
		for f in get_tree().get_nodes_in_group("foes"): if f is Bride and not f.real: f.die(false)

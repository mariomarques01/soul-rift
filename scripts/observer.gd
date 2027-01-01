class_name Observer extends Foe
## Lento sob o olhar do jogador, veloz fora dele. Aparece pelas costas e investe.

var eye: MeshInstance3D
var eye_mat: ShaderMaterial
var body: SpectreModel
var watched := false
var hits := 0
var lunge := Vector3.ZERO
var did := false
var cool := 1.0
var heat := 0.0
var fade := 1.0
var trail := 0.0
const PURPLE := Color("a24dff")
const P := {
	idle = { chest = Vector3(10, 0, 0), head = Vector3(-6, 0, 0), "arm.l" = Vector3(-14, 0, 6), "fore.l" = Vector3(-18, 0, 0), "hand.l" = Vector3(8, 0, 0) },
	stalk = { chest = Vector3(20, 0, 0), head = Vector3(-16, 0, 0), "arm.l" = Vector3(-34, 0, 14), "arm.r" = Vector3(-8, 0, -12), "fore.l" = Vector3(-34, 0, 0), "fore.r" = Vector3(-22, 0, 0), tail = Vector3(-14, 0, 0) },
	wind = { chest = Vector3(-10, 0, 0), head = Vector3(12, 0, 0), "arm.l" = Vector3(-118, 0, 34), "fore.l" = Vector3(-30, 0, 0), "hand.l" = Vector3(-26, 0, 0), tail = Vector3(10, 0, 0) },
	lunge = { chest = Vector3(42, 0, 0), head = Vector3(-34, 0, 0), "arm.l" = Vector3(-74, 0, -10), "fore.l" = Vector3(-10, 0, 0), "hand.l" = Vector3(18, 0, 0), tail = Vector3(-46, 0, 0) },
	recover = { chest = Vector3(36, 0, 0), head = Vector3(14, 0, 0), "arm.l" = Vector3(-4, 0, 4), "fore.l" = Vector3(-6, 0, 0) },
	seize = { chest = Vector3(-6, 0, 0), head = Vector3(4, 0, 0), "arm.r" = Vector3(-88, 0, 4), "fore.r" = Vector3(-6, 0, 0), "hand.r" = Vector3(-34, 0, 0), "arm.l" = Vector3(10, 0, 34), "fore.l" = Vector3(-30, 0, 0), tail = Vector3(8, 0, 0) },
	hold = { chest = Vector3(-16, 0, 0), head = Vector3(10, 0, 8), "arm.r" = Vector3(-112, 0, 0), "fore.r" = Vector3(-4, 0, 0), "hand.r" = Vector3(28, 0, 0), "arm.l" = Vector3(-60, 0, 30), "fore.l" = Vector3(-50, 0, 0), tail = Vector3(14, 0, 0) },
	weak = { chest = Vector3(44, 0, 8), head = Vector3(22, 14, 0), "arm.l" = Vector3(-26, 0, 2), "arm.r" = Vector3(-52, 0, 10), "fore.l" = Vector3(-60, 0, 0) },
}

func _init() -> void:
	id = "observer"; hp_max = Game.ENTITIES.observer.hp; tint = PURPLE; radius = .62; height = 2.75
	body = SpectreModel.make("observer", { rim_col = PURPLE, rim = 1.15, gain = .62, fade_h = .85 }); add_child(body); mat = body.mat
	eye_mat = Mats.shader("eye"); eye = Mats.sphere(.186, eye_mat, Vector3(0, .285, .045), null); eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; body.attach("head", eye)
	var l := Mats.omni(PURPLE, 1.1, 2.6, Vector3(0, .25, .5), self); remove_child(l); body.attach("head", l); body.set_pose(P.idle)

func demo(s: String) -> void: body.set_pose(P.get(s, P.idle)); heat = 1.0 if s in ["wind", "lunge"] else 0.0; _paint()

func on_hit(_a: float, k: float) -> void:
	hits += 1
	if state == "wind" and k >= 1.5 : go("recover"); exposed = 1.2; heat = 0
	elif hits >= 5 and state in ["idle", "stalk"] and not weak and hp > hp_max * .35: hits = 0; go("vanish"); Sfx.at("teleport", global_position, .8)

func tk_pose(s: String) -> void: body.set_pose(P[s], 110); body.position.y = .12 + sin(st * 9) * .03; heat = minf(1, st); fade = 1; _paint()
func hand() -> Vector3: return body.skel.global_transform * body.skel.get_bone_global_pose(body.bones["hand.r"]).origin

func weak_move(dt: float) -> void:
	heat = 0; fade = 1; body.set_pose(P.weak, 40); body.position.y = -.25 + sin(st * 3) * .04; face(to_player(), dt, 3); _paint()

func _seen() -> bool:
	var c := get_viewport().get_camera_3d()
	if c == null: return false
	var d := (center() - c.global_position); return d.normalized().dot(-c.global_basis.z) > .87 and d.length() < 22

func think(dt: float) -> void:
	watched = _seen(); cool -= dt; var d := to_player(); var dist := d.length(); var dir := d.normalized()
	body.position.y = sin(st * 2.2) * .06; body.set_pose(P.get(state, P.idle), 260.0 if state in ["lunge", "wind"] else 60.0)
	var lk := d.normalized().rotated(Vector3.UP, -rotation.y); eye_mat.set_shader_parameter("gaze", Vector2(lk.x, -.25)); trail -= dt
	if trail <= 0 and (state == "lunge" or (state == "stalk" and not watched)): trail = .07 if state == "lunge" else .16; _ghost_trail()
	match state:
		"idle", "stalk":
			face(d, dt); heat = move_toward(heat, 0, dt * 3); fade = lerpf(fade, .72 if watched else 1.0, dt * 4)
			var sp := (1.3 if watched else 6.2) * speed_k
			if dist > 2.0: position += dir * sp * dt
			if dist < 3.4 and cool <= 0: go("wind"); Sfx.at("charge", global_position, .7, 1.3)
			elif watched and st > 4.5: go("vanish"); Sfx.at("teleport", global_position, .8)
		"vanish":
			fade = move_toward(fade, 0, dt * 4); mat.set_shader_parameter("dissolve", clampf(st / .35, 0, 1)); eye.visible = st < .2
			if st > .75:
				var back: Vector3 = player.global_basis.z if not player.has_method("aim_back") else player.aim_back()
				position = player.global_position + Vector3(back.x, 0, back.z).normalized() * 3.2; position.y = home.y; reset_physics_interpolation()
				mat.set_shader_parameter("dissolve", 0.0); eye.visible = true; fade = 1; rotation.y = atan2(-back.x, -back.z); cool = 0
				Fx.ring(global_position, tint, 2, .4); Sfx.at("whisper", global_position, 1.2); if mission: mission.threat_behind(self)
				go("wind"); Sfx.at("charge", global_position, .8, 1.3)
		"wind": # olho vermelho = vai investir
			face(d, dt, 10); heat = minf(1, st / .5); fade = 1
			if st > .72 / speed_k: lunge = dir; did = false; go("lunge"); Sfx.at("slash", global_position, .8, .7)
		"lunge":
			position += lunge * 15 * dt
			if not did and to_player().length() < 1.35: did = strike(1.5, PI, 17)
			if st > .32: go("recover"); exposed = 1.1
		"recover":
			heat = move_toward(heat, 0, dt * 2); body.position.y = -.12
			if st > 1.1: cool = 1.1; go("stalk")
	_paint()

func _paint() -> void:
	mat.set_shader_parameter("alpha", fade); mat.set_shader_parameter("heat", heat); eye_mat.set_shader_parameter("heat", heat); eye_mat.set_shader_parameter("slit", .05 + .08 * (1 - heat) if not watched else .035); eye_mat.set_shader_parameter("power", (1.0 + heat * .8) * (.55 + .3 * sin(st * 11) if weak else 1.0))

## Rastro de silhuetas roxas quando se move rápido.
func _ghost_trail() -> void:
	if Game.opt.quality == 0 and state != "lunge": return
	Fx.afterimage(body, PURPLE, .32)

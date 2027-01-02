class_name Gravedigger extends Undead
## Boss: O Coveiro. Três fases, aviso em todo ataque e janela clara para punir.

signal phase_changed(n: int)
var phase := 1
var combo := 0
var did := false
var spin_dir := Vector3.ZERO
var last := ""
var yaw := 0.0
var core: MeshInstance3D
var shovel: Node3D

func _init() -> void:
	id = "gravedigger"; hp_max = Game.ENTITIES.gravedigger.hp; radius = 1.25; height = 4.0; can_capture = false; big = true; tint = Game.COL.soul
func _ready() -> void:
	load_model("res://assets/chars/Skeleton_Warrior.glb", 1.75, Game.COL.soul); spawn_t = 3.0; act("Spawn_Ground_Skeletons", .55, 0)
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	for m in model.find_children("*", "MeshInstance3D", true, false): if "Sword" in m.name or "Shield" in m.name or "Axe" in m.name: m.visible = false
	var h := BoneAttachment3D.new(); h.bone_name = "handslot.r"; sk.add_child(h); shovel = make_shovel(); h.add_child(shovel)
	var c := BoneAttachment3D.new(); c.bone_name = "chest"; sk.add_child(c); core = Mats.sphere(.17, Mats.glow(Game.COL.soul, 3), Vector3(0, .12, .3), c)
	Mats.omni(Game.COL.soul, 2.2, 7, Vector3(0, 2.6, 1.2), self)

static func make_shovel() -> Node3D:
	var n := Node3D.new(); var wood := Mats.solid(Color(.2, .12, .07)); var iron := Mats.solid(Color(.3, .34, .36), .4, .5)
	Mats.cyl(.045, .045, 1.9, wood, Vector3(0, .35, 0), n); Mats.box(Vector3(.3, .07, .07), wood, Vector3(0, -.6, 0), n)
	Mats.box(Vector3(.5, .62, .06), iron, Vector3(0, 1.5, 0), n); var tip := Mats.box(Vector3(.36, .36, .055), iron, Vector3(0, 1.81, 0), n); tip.rotation.z = PI / 4
	for x in [-.19, 0, .19]: Mats.box(Vector3(.03, .5, .075), Mats.glow(Game.COL.soul, 2.2), Vector3(x, 1.52, 0), n)
	return n

func on_hit(_a: float, _k: float) -> void:
	push = Vector3.ZERO
	var p := 3 if hp < hp_max * .34 else 2 if hp < hp_max * .67 else 1
	if p > phase and alive and hp > 0: phase = p; go("rage"); act("Taunt_Longer", 1.3); Sfx.play("roar", 1, 1.0 + .1 * phase); Fx.kick(.8); phase_changed.emit(p)

func pick() -> void:
	var d := to_player().length(); var o := ["slam", "graves"]
	if d < 5: o.append_array(["combo", "combo"])
	if phase >= 2: o.append("wave")
	if phase >= 3: o.append("spin")
	o.erase(last); last = o.pick_random(); did = false; yaw = atan2(to_player().x, to_player().z)
	match last:
		"combo": combo = 0; _swing()
		"slam": go("slam"); act("2H_Melee_Attack_Chop", .55); Sfx.at("charge", global_position, 1, .5); Fx.warn(global_position + to_player().normalized() * 2.4, 3.2, 1.0)
		"graves": go("graves"); act("Spellcast_Raise", .9); Sfx.at("roar", global_position, .5, 1.5)
		"wave": go("wave"); act("2H_Melee_Attack_Slice", .6); Sfx.at("charge", global_position, 1, .8)
		"spin": go("spinwind"); act("2H_Melee_Idle"); Sfx.at("charge", global_position, 1, .6); spin_dir = to_player().normalized()

func _swing() -> void:
	go("combo"); did = false; act("2H_Melee_Attack_Slice" if combo % 2 == 0 else "2H_Melee_Attack_Stab", .75); yaw = atan2(to_player().x, to_player().z); Fx.warn(global_position, 4.6, .62, Game.COL.evil, 1.0, yaw + PI)

func think(dt: float) -> void:
	dt *= speed_k; cool -= dt; var d := to_player(); var dist := d.length(); core.scale = Vector3.ONE * (2.0 + .5 * sin(st * 14) if exposed > 0 else 1.0)
	match state:
		"idle":
			face(d, dt, 4)
			if dist > 3.4: position += d.normalized() * (2.6 + .7 * phase) * dt; act("Walking_A" if phase < 3 else "Running_A", 1.0 if phase < 3 else .7)
			else: act("2H_Melee_Idle")
			if cool <= 0: pick()
		"rage":
			if st > 1.6:
				for i in phase + 1:
					var a := TAU * i / (phase + 1) + randf(); mission.spawn_minion(global_position + Vector3(cos(a), 0, sin(a)) * 4.5)
				cool = 1.2; go("idle")
		"combo":
			rotation.y = lerp_angle(rotation.y, yaw, dt * 12)
			if st < .5 and dist > 2.5: position += d.normalized() * 3 * dt
			if not did and st > .62: did = true; strike(4.6, 1.0, 19); Sfx.at("slash", global_position, 1.2, .6); Fx.kick(.2)
			if st > 1.0:
				combo += 1
				if combo < 1 + phase and dist < 7: _swing()
				else: rest(.8)
		"slam":
			rotation.y = lerp_angle(rotation.y, yaw, dt * 10)
			if not did and st > 1.0:
				did = true; var p := global_position + Vector3(sin(yaw), 0, cos(yaw)) * 2.4; Sfx.at("slam", p, 1.6); Fx.kick(.7); Fx.spark(p + Vector3.UP * .3, Color(.5, .45, .35), 1.6, .5); mission.shockwave(p, 11.0, dmg(20), 9.0)
				if player.global_position.distance_to(p) < 3.2: player.hurt(dmg(28), d.normalized())
				exposed = 2.4; anim.speed_scale = .05 # pá presa no chão
			if st > 3.2: anim.speed_scale = 1; rest(.3)
		"graves":
			face(d, dt, 3)
			if fmod(st, .42) < dt and st < .42 * (3 + phase): mission.eruption(player.global_position + player.velocity * .35, 1.9, .85, dmg(18))
			if st > .42 * (3 + phase) + .6: rest(.6)
		"wave":
			rotation.y = lerp_angle(rotation.y, yaw, dt * 8)
			if not did and st > .8:
				did = true; Sfx.at("slash", global_position, 1.3, .5)
				for i in 5 + phase * 2: mission.orb(global_position + Vector3.UP * 1.3, Vector3(sin(yaw), 0, cos(yaw)).rotated(Vector3.UP, (i - (4 + phase * 2) / 2.0) * .2), dmg(12), Game.COL.soul, 9.0, false)
			if st > 1.5: rest(.7)
		"spinwind":
			face(d, dt, 8); spin_dir = d.normalized()
			if fmod(st, .3) < dt: Fx.beam(global_position + Vector3.UP * .3, global_position + spin_dir * 12 + Vector3.UP * .3, Game.COL.evil, .12, .25)
			if st > 1.0: go("spin"); act("2H_Melee_Attack_Spinning", 1.3); anim.get_animation("2H_Melee_Attack_Spinning").loop_mode = Animation.LOOP_LINEAR
		"spin":
			spin_dir = spin_dir.lerp(d.normalized(), dt * .9).normalized(); position += spin_dir * 8.5 * dt
			if fmod(st, .35) < dt: Sfx.at("slash", global_position, 1, .6); Fx.ring(global_position, Game.COL.evil, 3.4, .35, .7); strike(3.3, PI, 15)
			if st > 2.6: exposed = 2.2; rest(2.2); act("Block_Hit", .3)
		"rest":
			if st > cool and st > .2: cool = .5 / phase; act("2H_Melee_Idle"); go("idle")
func rest(t: float) -> void: go("rest"); cool = t

func _death_anim(_c: bool) -> void:
	anim.speed_scale = 1; act("Death_C_Skeletons", .55, .1); Sfx.play("roar", 1, .7); Fx.kick(1)
	var t := create_tween()
	for i in 6: t.tween_callback(func(): Fx.spark(center() + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0), tint, 2, 1); Fx.ring(global_position, tint, 7, .6)); t.tween_interval(.3)
	t.tween_property(self, "position:y", position.y - 3, 1.5); t.tween_callback(queue_free)

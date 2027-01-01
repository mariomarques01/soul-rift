class_name Foe extends Node3D
## Base de toda entidade: vida, dano, enfraquecimento, captura e morte.

signal gone(foe: Foe, captured: bool)

const WEAK_AT := 0.28
const WEAK_TIME := 9.0

var id := ""
var hp := 100.0
var hp_max := 100.0
var radius := 0.6
var height := 2.0
var weak := false
var weak_t := 0.0
var cap := 0.0            # progresso da captura, 0..1
var capturing := false
var alive := true
var real := true          # ilusões não contam, não capturam
var can_capture := true
var solid := false        # preso pelas paredes?
var exposed := 0.0        # janela de contra-ataque: dano x1.5
var stun := 0.0
var push := Vector3.ZERO
var flash := 0.0
var mat: ShaderMaterial
var mission: Node
var player: Node3D
var speed_k := 1.0
var bounds := 0.0         # raio máximo a partir de `home`
var home := Vector3.ZERO
var state := "idle"
var st := 0.0
var spawn_t := 0.0
var tint := Color.WHITE

func setup(m: Node, p: Node3D, pos: Vector3) -> void:
	mission = m; player = p; position = pos; home = pos; add_to_group("foes")
	hp_max *= Game.threat_hp(); hp = hp_max; spawn_t = 0.9

func center() -> Vector3: return global_position + Vector3(0, height * 0.55, 0)
func to_player() -> Vector3:
	var d := player.global_position - global_position; d.y = 0; return d
func dmg(v: float) -> float: return v * Game.threat_dmg()
func go(s: String) -> void: state = s; st = 0.0

func hit(amount: float, dir: Vector3, crit := false, knock := 0.0) -> void:
	if not alive or spawn_t > 0.3: return
	if exposed > 0: amount *= 1.5
	hp -= amount; flash = 1.0; push += Vector3(dir.x, 0, dir.z).normalized() * knock
	Fx.number(center() + Vector3(0, height * 0.4, 0), str(int(round(amount))), Game.COL.gold if crit or exposed > 0 else Color.WHITE, 1.3 if crit else 0.9)
	Sfx.at("crit" if crit else "hit", global_position, 0.8)
	on_hit(amount, knock)
	if can_capture and real and not weak and hp <= hp_max * WEAK_AT and hp > -hp_max * 0.25:
		_weaken()
	elif hp <= 0.0: die(false)

func on_hit(_a: float, _k: float) -> void: pass

## No limite, a entidade para e pode ser capturada. O primeiro golpe nunca pula essa janela.
func _weaken() -> void:
	weak = true; weak_t = WEAK_TIME; hp = maxf(hp, hp_max * 0.12); go("weak"); Sfx.at("charge", global_position, 0.6, 0.7)
	Fx.ring(global_position, Game.COL.soul, 2.4, 0.6); if mission: mission.on_weak(self)

func capture_tick(dt: float, rate: float) -> bool:
	capturing = true; cap += dt * rate
	if cap >= 1.0: die(true); return true
	return false

func die(was_captured: bool) -> void:
	if not alive or player == null: return
	alive = false; remove_from_group("foes")
	if was_captured:
		Sfx.play("reward", 0.9); Fx.ring(global_position, Game.COL.soul, 4.0, 0.7, 1.5); Fx.flash(center(), Game.COL.soul, 6, 9, 0.4)
	else:
		Sfx.at("ghost_die", global_position, 0.8); Fx.spark(center(), tint, 1.2, 0.6); Fx.flash(center(), tint, 4, 7, 0.3)
	gone.emit(self, was_captured); _death_anim(was_captured)

func _death_anim(c: bool) -> void:
	var t := create_tween().set_parallel()
	if c:
		t.tween_property(self, "scale", Vector3.ONE * 0.05, 0.35).set_ease(Tween.EASE_IN); t.tween_property(self, "global_position", player.global_position + Vector3.UP * 1.2, 0.35)
	elif mat: t.tween_method(func(v): mat.set_shader_parameter("dissolve", v), 0.0, 1.0, 0.7)
	t.chain().tween_callback(queue_free)

func _physics_process(dt: float) -> void:
	if not alive or player == null: return
	st += dt; flash = move_toward(flash, 0, dt * 7); exposed = maxf(0, exposed - dt); stun = maxf(0, stun - dt)
	if not capturing: cap = maxf(0, cap - dt * 0.35)
	capturing = false
	if mat:
		mat.set_shader_parameter("flash", flash * 0.7); mat.set_shader_parameter("weak", 1.0 if weak else 0.0)
	if spawn_t > 0:
		spawn_t -= dt
		if mat: mat.set_shader_parameter("dissolve", clampf(spawn_t / 0.9, 0, 1))
		if spawn_t <= 0 and mat: mat.set_shader_parameter("dissolve", 0.0)
		return
	if push.length() > 0.05: position += push * dt * 5.0; push = push.lerp(Vector3.ZERO, minf(1, dt * 7))
	if weak:
		weak_t -= dt
		if weak_t <= 0: weak = false; hp = hp_max * 0.45; cap = 0; can_capture = true; go("idle"); Fx.ring(global_position, Game.COL.evil, 2.5)
		else: weak_move(dt)
	elif stun <= 0: think(dt * 1.0)
	if bounds > 0:
		var d := position - home; d.y = 0
		if d.length() > bounds: position = home + d.normalized() * bounds + Vector3(0, position.y - home.y, 0)

func weak_move(_dt: float) -> void: pass
func think(_dt: float) -> void: pass

func face(dir: Vector3, dt: float, rate := 8.0) -> void:
	if dir.length() > 0.05: rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), minf(1, dt * rate))

## Golpe corpo a corpo: acerta se o jogador estiver no alcance e no ângulo.
func strike(reach: float, ang: float, amount: float) -> bool:
	var d := to_player()
	if d.length() <= reach and (ang >= PI or absf(wrapf(atan2(d.x, d.z) - rotation.y, -PI, PI)) <= ang):
		return player.hurt(dmg(amount), d.normalized())
	return false

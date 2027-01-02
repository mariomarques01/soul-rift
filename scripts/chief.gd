class_name Chief extends Foe
## Chefe de três fases que não morre com tiro: cai, e alguém precisa levar a alma dele.

signal phase_changed(n: int)
var body: SpectreModel
var phase := 1
var last := ""
var did := false
var n := 0
var cool := 1.6
var side := 1.0
var yaw := 0.0

func on_hit(_a: float, _k: float) -> void:
	push = Vector3.ZERO; var p := 3 if hp < hp_max * .34 else 2 if hp < hp_max * .67 else 1
	if p > phase and alive and not weak: phase = p; go("rage"); did = false; exposed = 0; Fx.kick(.9); Fx.ring(global_position, tint, 11, .9, 2.4); Soulfx.shell(mission, center(), tint, 4.5, .8); _enrage(); phase_changed.emit(p)
func die(c: bool) -> void:
	if c or pure: super.die(c); return
	if weak: hp = 1; return
	hp = 1; weak = true; weak_t = 9e9; can_capture = true; go("weak"); exposed = 0; stun = 0; Fx.stop(.2); Fx.kick(.8); Soulfx.crack(mission, global_position, tint, 5, 6); Soulfx.shell(mission, center(), Color(1, .9, .7), 4, .9); _fall(); mission.boss_falls()
func purify(a: float) -> void:
	if weak: pure = true; die(false)
	else: hit(a, Vector3.ZERO, true)
func rest(t: float) -> void: go("rest"); cool = t
func _enrage() -> void: pass
func _fall() -> void: pass

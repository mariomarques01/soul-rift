class_name Minion extends Undead
## Morto invocado pelo Coveiro: simples, lento, perigoso em grupo.

func _init() -> void:
	id = "minion"; hp_max = 42; can_capture = false; radius = .55; height = 1.7; tint = Game.COL.soul
func _ready() -> void:
	load_model("res://assets/chars/Skeleton_Minion.glb", .8, Game.COL.soul); spawn_t = 1.3; act("Spawn_Ground_Skeletons", 1.4, 0)

func think(dt: float) -> void:
	cool -= dt; var d := to_player(); var dist := d.length()
	match state:
		"idle":
			face(d, dt, 6)
			if dist > 1.7: position += d.normalized() * 2.9 * speed_k * dt; act("Running_A", .8)
			else: act("Idle")
			if dist < 2.0 and cool <= 0: go("swing"); act("1H_Melee_Attack_Chop", .75); Fx.warn(global_position + d.normalized() * .9, 1.3, .55)
		"swing":
			if st > .55: strike(2.1, .9, 10); Sfx.at("slash", global_position, .6); go("rest")
		"rest":
			if st > .8: cool = .7; go("idle")

func _death_anim(_c: bool) -> void:
	act("Death_C_Skeletons", 1.6, .05); var t := create_tween(); t.tween_interval(1.6); t.tween_property(self, "position:y", position.y - 1.5, .6); t.tween_callback(queue_free)

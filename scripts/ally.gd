class_name Ally extends Undead
## Morto erguido pelo jogador com a alma do Necromante: persegue fantasmas até a terra chamá-lo de volta.
var life := 14.0
var power := 15.0
var prey: Foe

func _init() -> void:
	id = "ally"; can_capture = false; real = false; radius = .5; height = 1.7; tint = Game.COL.soul
## Não entra no grupo "foes": ninguém mira nele e ele não mira em você.
func rise_up(m: Node, p: Node3D, at: Vector3, pw: float) -> void:
	mission = m; player = p; position = at; home = at; power = pw; load_model("res://assets/chars/Skeleton_Minion.glb", .8, Game.COL.soul)
	for q: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false): # osso esverdeado: não se confunde com os inimigos
		if not "Eyes" in q.name: for i in q.mesh.get_surface_count(): var mt: BaseMaterial3D = q.mesh.surface_get_material(i).duplicate(); mt.albedo_color = Color(.16, .34, .25); q.set_surface_override_material(i, mt)
	act("Spawn_Ground_Skeletons", 1.6, 0); spawn_t = 1.1; Fx.sigil(at, Game.COL.soul, 1.3, 1.6); Fx.pillar(at, Game.COL.soul, .5, 2.6, .9); Sfx.at("slam", at, .6, .7)
func _prey() -> Foe:
	var b: Foe = null; var bd := 15.0
	for f: Foe in get_tree().get_nodes_in_group("foes"): var d := f.global_position.distance_to(global_position); if f.alive and not f.weak and f.spawn_t <= .3 and d < bd: bd = d; b = f
	return b
func think(dt: float) -> void:
	life -= dt; cool -= dt; if life <= 0: alive = false; _death_anim(false); return
	if not is_instance_valid(prey) or not prey.alive or prey.weak: prey = _prey()
	var to: Vector3 = (prey.global_position if prey else player.global_position) - global_position; to.y = 0; var L := to.length(); var near: float = 1.5 + (prey.radius if prey else .8)
	match state:
		"idle":
			face(to, dt, 8)
			if L > near:
				var q := to.normalized() * 4.4 * dt; if player.clear_line(global_position + Vector3.UP * .8, global_position + Vector3.UP * .8 + to.normalized() * .5): position += q
				act("Running_A", 1.1)
			else: act("Idle")
			if prey and L < near + .3 and cool <= 0: go("swing"); act("1H_Melee_Attack_Chop", 1.2)
		"swing":
			if st > .36: if is_instance_valid(prey) and prey.alive and not prey.weak: prey.hit(power, to, false, 1.0); Fx.spark(prey.center(), Game.COL.soul, .6); Sfx.at("slash", global_position, .6)
			if st > .36: cool = .55; go("idle")

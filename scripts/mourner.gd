class_name Mourner extends Foe
## Amortalhado da cripta: fantasma fraco que anda em bando, cerca o caçador e investe gritando.

var body: SpectreModel
var cool := randf_range(.6, 1.6)
var side := 1.0 if randf() < .5 else -1.0
var aim := Vector3.ZERO
var did := false
var moan := randf_range(.5, 4)
const COLD := Color(.35, .95, .85)
const WALK := { chest = Vector3(14, 0, 0), head = Vector3(-8, 0, 12), jaw = Vector3(8, 0, 0), "arm.l" = Vector3(-62, 0, 10), "fore.l" = Vector3(-26, 0, 0), "hand.l" = Vector3(-24, 0, 0), "arm.r" = Vector3(-44, 0, -14), "fore.r" = Vector3(-38, 0, 0) }

static func model() -> SpectreModel: return SpectreModel.make("amortalhado", { rim_col = COLD, rim = .55, gain = .85, fade_h = .8 })
func _init() -> void:
	id = "minion"; hp_max = 46; can_capture = false; radius = .5; height = 1.9; tint = COLD # conta como morto comum
	body = model(); add_child(body); mat = body.mat; body.set_pose(WALK)
func demo(s: String) -> void: body.set_pose(Wraith.P.get(s, WALK), 400)
func voices() -> Array: return ["breath", "whisper", "cry"]
func think(dt: float) -> void:
	dt *= speed_k; cool -= dt; moan -= dt; var d := to_player(); var L := d.length(); var f := d.normalized(); body.position.y = .10 + sin(st * 1.9 + side) * .07
	if moan <= 0: moan = randf_range(4, 8); Sfx.at(voices().pick_random(), center(), .7, randf_range(.7, .95))
	match state:
		"idle":
			face(d, dt, 6); body.set_pose(WALK, 60); var w := f.cross(Vector3.UP) * side * (.9 if L < 5 else .25) * sin(st * .9 + side); var apart := Vector3.ZERO
			for o: Foe in get_tree().get_nodes_in_group("foes"): if o != self: var q := global_position - o.global_position; q.y = 0; if q.length() < 1.3 and q.length() > .01: apart += q.normalized() * (1.3 - q.length())
			glide((f * (2.7 if L > 2.6 else .5) + w + apart * 2.5), dt, 4)
			if L < 3.4 and cool <= 0: aim = f; did = false; go("wind"); body.set_pose(Wraith.P.raise, 170); Sfx.at("breath", center(), 1, 1.3); Fx.warn(global_position + f * 1.3, 1.25, .55)
		"wind": face(d, dt, 5); aim = f; if st > .55: go("lunge"); body.set_pose(Wraith.P.lunge, 220); Sfx.at("scream", center(), .55, 1.35)
		"lunge":
			position += aim * 8.5 * dt * (1 - st / .42) * 1.4
			if not did and L < 1.35: did = strike(1.5, 1.4, 9)
			if st > .42: go("rest"); body.set_pose(Wraith.P.recover, 50)
		"rest": if st > .9: cool = randf_range(.7, 1.6); side = -side; go("idle")

class_name HunterModel extends Node3D
## Visual do Hunter: modelo, armas, Soul Core e mistura de animações (corpo todo + tronco).

var tree: AnimationTree
var anim: AnimationPlayer
var gun: Node3D
var blade: Node3D
var muzzle: Node3D
var core: MeshInstance3D
var core_light: OmniLight3D
var over: StandardMaterial3D
var skel: Skeleton3D
var aim := 0.0
var bp := Vector2.ZERO
const UP := ["chest", "head", "upperarm.l", "lowerarm.l", "wrist.l", "hand.l", "handslot.l", "upperarm.r", "lowerarm.r", "wrist.r", "hand.r", "handslot.r", "spine"]

func _ready() -> void:
	var m: Node3D = load("res://assets/chars/hunter.glb").instantiate(); m.scale = Vector3.ONE * .78; add_child(m)
	anim = m.find_children("*", "AnimationPlayer", true, false)[0]; skel = m.find_children("*", "Skeleton3D", true, false)[0]
	var mt := StandardMaterial3D.new(); mt.albedo_texture = load("res://assets/chars/hunter_tex.png"); mt.roughness = .75; mt.rim_enabled = true; mt.rim = .35; mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	over = StandardMaterial3D.new(); over.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; over.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; over.albedo_color = Color.BLACK
	for i: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		if "Crossbow" in i.name or "Knife" in i.name or "Throwable" in i.name: i.visible = false
		else: i.material_override = mt; i.material_overlay = over
	var r := _bone("handslot.r"); gun = Node3D.new(); r.add_child(gun); blade = make_blade(); blade.visible = false; r.add_child(blade)
	var w := _bone("lowerarm.l"); var t := TorusMesh.new(); t.inner_radius = .13; t.outer_radius = .2; t.rings = 16; t.ring_segments = 8
	Mats.mesh(t, Mats.solid(Color(.12, .13, .17), .3, .7), Vector3(0, .13, 0), w); core = Mats.sphere(.1, Mats.glow(Game.COL.tech, 2.6), Vector3(0, .13, -.17), w); core_light = Mats.omni(Game.COL.tech, .5, 2.5, Vector3(0, .1, -.3), w)
	set_gun(Game.weapon); _tree(m); skel.add_child(HeadSize.new())

## Cabeça menor que a do modelo original: proporção mais adulta e mira livre.
class HeadSize extends SkeletonModifier3D:
	func _process_modification_with_delta(_d: float) -> void:
		var s := get_skeleton(); s.set_bone_pose_scale(s.find_bone("head"), Vector3.ONE * .74)

func _bone(n: String) -> BoneAttachment3D:
	var b := BoneAttachment3D.new(); b.bone_name = n; skel.add_child(b); return b

static func make_gun(id: String) -> Node3D:
	var g := Node3D.new(); var dark := Mats.solid(Color(.1, .11, .15), .35, .6); var steel := Mats.solid(Color(.34, .37, .45), .3, .7); var gl := Mats.glow(Game.WEAPONS[id].color, 2.4); var mz := Marker3D.new(); mz.name = "Muzzle"
	# cano aponta para +Z local
	if id == "pistol":
		Mats.box(Vector3(.1, .15, .5), dark, Vector3(0, .1, .2), g); Mats.box(Vector3(.115, .05, .36), steel, Vector3(0, .17, .2), g); Mats.box(Vector3(.09, .24, .12), dark, Vector3(0, -.05, 0), g)
		for z in [.1, .2, .3]: Mats.box(Vector3(.125, .035, .045), gl, Vector3(0, .1, z), g)
		Mats.cyl(.045, .045, .1, gl, Vector3(0, .1, .47), g).rotation.x = PI / 2; mz.position = Vector3(0, .1, .55)
	else:
		for x in [-.06, .06]: Mats.cyl(.06, .06, .8, steel, Vector3(x, .12, .45), g).rotation.x = PI / 2; Mats.cyl(.045, .045, .03, gl, Vector3(x, .12, .86), g).rotation.x = PI / 2
		Mats.box(Vector3(.2, .17, .36), dark, Vector3(0, .09, .05), g); Mats.box(Vector3(.16, .1, .3), Mats.solid(Color(.24, .13, .08)), Vector3(0, .02, .42), g); Mats.box(Vector3(.1, .2, .42), Mats.solid(Color(.24, .13, .08)), Vector3(0, -.03, -.28), g)
		for z in [-.05, .05, .15]: Mats.box(Vector3(.215, .09, .03), gl, Vector3(0, .1, z), g)
		mz.position = Vector3(0, .12, .9)
	g.add_child(mz); return g

static func make_blade() -> Node3D:
	var n := Node3D.new(); Mats.cyl(.03, .035, .32, Mats.solid(Color(.1, .08, .12)), Vector3.ZERO, n); Mats.box(Vector3(.16, .03, .1), Mats.solid(Color(.7, .55, .25), .3, .7), Vector3(0, .17, 0), n)
	Mats.box(Vector3(.025, 1.15, .09), Mats.glow(Color("b6ffe0"), 1.5), Vector3(0, .75, 0), n); Mats.box(Vector3(.05, 1.1, .03), Mats.glow(Game.COL.soul, 2.4), Vector3(0, .74, .05), n); return n

func set_gun(id: String) -> void:
	for c in gun.get_children(): c.free()
	var g := make_gun(id); gun.add_child(g); muzzle = g.get_node("Muzzle")

func _tree(m: Node3D) -> void:
	for n in ["Idle", "Running_A", "Running_Strafe_Left", "Running_Strafe_Right", "Walking_Backwards", "1H_Ranged_Aiming", "Cheer"]: anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	var bt := AnimationNodeBlendTree.new(); var bs := AnimationNodeBlendSpace2D.new(); bs.min_space = Vector2(-1, -1); bs.max_space = Vector2(1, 1)
	for p in [["Idle", Vector2.ZERO], ["Running_A", Vector2(0, 1)], ["Walking_Backwards", Vector2(0, -1)], ["Running_Strafe_Left", Vector2(-1, 0)], ["Running_Strafe_Right", Vector2(1, 0)]]: bs.add_blend_point(_an(p[0]), p[1], -1, p[0])
	bs.sync = true; bt.add_node("loco", bs); bt.add_node("aimp", _an("1H_Ranged_Aiming"))
	var b := AnimationNodeBlend2.new(); _filter(b); bt.add_node("aim", b); bt.connect_node("aim", 0, "loco"); bt.connect_node("aim", 1, "aimp")
	var prev := "aim"
	for s in [["shoot", "1H_Ranged_Shoot", true], ["reload", "1H_Ranged_Reload", true], ["cast", "Spellcast_Raise", true], ["melee", "1H_Melee_Attack_Slice_Horizontal", true], ["melee2", "1H_Melee_Attack_Slice_Diagonal", true], ["hit", "Hit_A", true], ["dodge", "Dodge_Forward", false], ["death", "Death_A", false]]:
		var o := AnimationNodeOneShot.new(); o.fadein_time = .05; o.fadeout_time = .15
		if s[2]: _filter(o)
		if s[0] == "death": o.fadeout_time = 9999
		bt.add_node(s[0] + "_a", _an(s[1])); bt.add_node(s[0] + "_t", AnimationNodeTimeScale.new()); bt.add_node(s[0], o)
		bt.connect_node(s[0] + "_t", 0, s[0] + "_a"); bt.connect_node(s[0], 0, prev); bt.connect_node(s[0], 1, s[0] + "_t"); prev = s[0]
	bt.connect_node("output", 0, prev)
	tree = AnimationTree.new(); tree.tree_root = bt; m.add_child(tree); tree.anim_player = tree.get_path_to(anim); tree.active = true

func _an(n: String) -> AnimationNodeAnimation: var a := AnimationNodeAnimation.new(); a.animation = n; return a
func _filter(n: AnimationNode) -> void:
	n.filter_enabled = true; var base := str(anim.get_node(anim.root_node).get_path_to(skel))
	for b in UP: n.set_filter_path(NodePath(base + ":" + b), true)

func shot(n: String, sp := 1.0) -> void:
	tree.set("parameters/%s_t/scale" % n, sp); tree.set("parameters/%s/request" % n, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	if n.begins_with("melee"): gun.visible = false; blade.visible = true
	elif n in ["shoot", "reload"]: gun.visible = true; blade.visible = false

func drive(local_v: Vector2, aiming: bool, dt: float) -> void:
	bp = bp.lerp(local_v.limit_length(1), minf(1, dt * 12)); aim = move_toward(aim, 1.0 if aiming else 0.0, dt * 6)
	tree.set("parameters/loco/blend_position", bp); tree.set("parameters/aim/blend_amount", aim)

func tint(c: Color) -> void: over.albedo_color = c
func core_color(c: Color, e: float) -> void: core.material_override = Mats.glow(c, snappedf(e, .5)); core_light.light_color = c; core_light.light_energy = .35 * e

class_name Undead extends Foe
## Corpo com esqueleto animado (modelo KayKit). Base dos mortos e do Coveiro.

var anim: AnimationPlayer
var model: Node3D
var mats: Array[ShaderMaterial] = []
var cool := 1.0
var over: StandardMaterial3D

func load_model(path: String, k: float, glow: Color) -> void:
	model = load(path).instantiate(); model.scale = Vector3.ONE * k; add_child(model); anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	over = StandardMaterial3D.new(); over.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; over.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; over.albedo_color = Color.BLACK
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		m.material_overlay = over
		if "Eyes" in m.name: m.material_override = Mats.glow(glow, 3)
	for n in ["Idle", "Idle_Combat", "Walking_D_Skeletons", "Walking_A", "Running_A", "2H_Melee_Idle"]:
		if anim.has_animation(n): anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR

func act(n: String, sp := 1.0, blend := .15) -> void: anim.play(n, blend, sp)
func paint() -> void:
	var g := flash * .5; var w := .25 + .2 * sin(st * 9) if weak else 0.0; var e := .22 * (.5 + .5 * sin(st * 14)) if exposed > 0 else 0.0
	over.albedo_color = Color(g + e, g + w + e * .7, g + w * .5)

func _physics_process(dt: float) -> void:
	super(dt); if alive: paint()

extends SceneTree

const Witness = preload("res://addons/npc_witness/witness.gd")
const S = Witness.Sight
const R = Witness.Reaction
const EYE := Vector3(0, 1, 0)
const FACE := Vector3.FORWARD
const ACTOR := Vector3(-1, 1, -4)
const ITEM := Vector3(1, 1, -4)
var sensor := Witness.new()
var checks := 0
var failures := 0

func expect(label: String, got: Variant, want: Variant) -> void:
	checks += 1
	if got != want:
		failures += 1
		printerr("FAIL ", label, "  expected ", want, "  got ", got)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var clear := sensor.observe(EYE, FACE * 4.0, ACTOR, ITEM)
	expect("both visible", clear.reaction(), R.ASK_ACTOR)
	var left := AABB(Vector3(-0.75, 0, -2.25), Vector3(0.5, 2, 0.5))
	var right := AABB(Vector3(0.25, 0, -2.25), Vector3(0.5, 2, 0.5))
	var partial := sensor.observe(EYE, FACE, ACTOR, ITEM, Witness.boxes([left]))
	expect("actor blocked", partial.actor, S.BLOCKED)
	expect("action visible", partial.action, S.CLEAR)
	expect("do not name unseen actor", partial.reaction(), R.INVESTIGATE)
	expect("actor alone", sensor.observe(EYE, FACE, ACTOR, ITEM, Witness.boxes([right])).reaction(), R.IGNORE)
	expect("both hidden", sensor.observe(EYE, FACE, ACTOR, ITEM, Witness.boxes([left, right])).reaction(), R.IGNORE)
	expect("zero forward", sensor.trace(EYE, Vector3.ZERO, ITEM), S.INVALID)
	expect("zero length", sensor.trace(EYE, FACE, EYE), S.INVALID)
	expect("not finite", sensor.trace(EYE, FACE, Vector3(NAN, 1, 0)), S.INVALID)
	expect("back", sensor.trace(EYE, FACE, EYE - FACE), S.OUTSIDE_CONE)
	expect("at reach", sensor.trace(EYE, FACE, EYE + FACE * 6), S.CLEAR)
	expect("past reach", sensor.trace(EYE, FACE, EYE + FACE * 6.01), S.TOO_FAR)
	expect("above", sensor.trace(EYE, FACE, EYE + Vector3.UP), S.OUTSIDE_CONE)
	sensor.field_of_view = 90
	expect("cone edge", sensor.trace(EYE, FACE, EYE + Vector3(1, 0, -1)), S.CLEAR)
	expect("outside edge", sensor.trace(EYE, FACE, EYE + Vector3(1.01, 0, -1)), S.OUTSIDE_CONE)
	sensor.field_of_view = 0
	expect("invalid FOV", sensor.trace(EYE, FACE, ITEM), S.INVALID)
	sensor.field_of_view = 360
	expect("full circle", sensor.trace(EYE, FACE, EYE - FACE), S.CLEAR)
	var surface := AABB(Vector3(-1, 0, -5), Vector3(2, 2, 1))
	var test_surface := Witness.boxes([surface])
	expect("touching wall", sensor.trace(EYE, FACE, EYE + FACE * 4, test_surface), S.CLEAR)
	expect("inside wall", sensor.trace(EYE, FACE, EYE + FACE * 4.01, test_surface), S.BLOCKED)
	expect("bad predicate", sensor.trace(EYE, FACE, ITEM, func(_a, _b): return 1), S.INVALID)
	expect("snapshot stable", partial.reaction(), R.INVESTIGATE)
	sensor.reach = -1
	expect("invalid reach", sensor.trace(EYE, FACE, ITEM), S.INVALID)
	sensor.reach = 6
	sensor.surface_margin = -1
	expect("invalid margin", sensor.trace(EYE, FACE, ITEM), S.INVALID)
	sensor.surface_margin = 0.002
	await check_physics()
	check_demo()
	print("NPC Witness: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func check_physics() -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = 4
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 2, 0.5)
	collider.shape = box
	wall.add_child(collider)
	wall.position = Vector3(-0.5, 1, -2)
	root.add_child(wall)
	await physics_frame
	await physics_frame
	var space := wall.get_world_3d().direct_space_state
	var seen := sensor.observe(EYE, FACE, ACTOR, ITEM, Witness.physics(space, 4))
	expect("wall masks one ray", seen.reaction(), R.INVESTIGATE)
	expect("different collision layer", sensor.trace(EYE, FACE, ACTOR, Witness.physics(space, 1)), S.CLEAR)
	var ignore := Witness.physics(space, 4, [wall.get_rid()])
	expect("excluded body", sensor.trace(EYE, FACE, ACTOR, ignore), S.CLEAR)
	wall.free()

func check_demo() -> void:
	var lab = preload("res://demo/lab.tscn").instantiate()
	root.add_child(lab)
	var outcomes := [R.ASK_ACTOR, R.INVESTIGATE, R.IGNORE, R.IGNORE]
	for i in 4:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = true
		button.position = lab.button(i).get_center()
		lab._input(button)
		expect("preset %d" % (i + 1), lab.sample().reaction(), outcomes[i])
	lab.choose(0)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = lab.actor
	lab._input(press)
	var drag := InputEventMouseMotion.new()
	drag.position = Vector2(89, 499)
	lab._input(drag)
	expect("drag outside cone", lab.sample().reaction(), R.INVESTIGATE)
	var reset := InputEventKey.new()
	reset.keycode = KEY_R
	reset.pressed = true
	lab._input(reset)
	expect("reset positions", lab.sample().reaction(), R.ASK_ACTOR)
	lab.free()

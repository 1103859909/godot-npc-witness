extends Node2D
## Top-down slices through a 3D visibility test. One small grid cell represents 0.5 m.
const Witness = preload("res://addons/npc_witness/witness.gd")
const ORIGIN := Vector2(344, 510)
const METER := 62.0
const MINT := Color("77e5bd")
const INK := Color("0b161f")
const WALL := Color("677d91")
const DIM := Color("aac0d0")
const TEXT := Color("eff6f7")
const AMBER := Color("ffb582")
const BLUE := Color("88bcff")
const GRID := Color("1e3443")
const MODES := ["Open", "Hide actor", "Hide action", "Hide both"]
const RESULTS := ["Stay idle", "Investigate", "Ask the actor"]
const CAPTIONS := [
	["The handoff was out of sight.", "Seeing a person is not enough."],
	["The item moved, but the person", "was hidden. Look for a cause."],
	["Both were visible at the handoff.", "The witness can ask who did it."]
]
const SIGHTS := ["Visible", "Invalid", "Out of range", "Outside view", "Blocked"]
var sensor := Witness.new()
var actor := Vector2(205, 239)
var action := Vector2(483, 239)
var walls: Array[Rect2] = []
var mode := 1
var drag := -1

func _ready() -> void:
	choose(1)

func choose(index: int) -> void:
	mode = index
	drag = -1
	actor = Vector2(205, 239)
	action = Vector2(483, 239)
	walls.clear()
	if mode == 1 or mode == 3:
		walls.append(Rect2(223, 359, 100, 17))
	if mode == 2 or mode == 3:
		walls.append(Rect2(365, 359, 100, 17))
	queue_redraw()

func to_world(p: Vector2) -> Vector3:
	return Vector3(p.x - ORIGIN.x, 0.0, p.y - ORIGIN.y) / METER

func sample() -> Witness.Observation:
	var blockers: Array[AABB] = []
	for wall in walls:
		var start := to_world(wall.position) + Vector3.DOWN
		var end := to_world(wall.end) + Vector3.UP
		blockers.append(AABB(start, end - start))
	return sensor.observe(Vector3.ZERO, Vector3.FORWARD,
		to_world(actor), to_world(action), Witness.boxes(blockers))

func button(index: int) -> Rect2:
	return Rect2(39 + 264 * index, 612, 249, 53)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_4:
			choose(event.keycode - KEY_1)
		elif event.keycode == KEY_R:
			choose(mode)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		drag = -1
		if event.pressed:
			for i in 4:
				if button(i).has_point(event.position):
					choose(i)
					return
			if event.position.distance_to(actor) < 28:
				drag = 0
			elif event.position.distance_to(action) < 28:
				drag = 1
	elif event is InputEventMouseMotion and drag >= 0:
		var p: Vector2 = event.position.clamp(Vector2(82, 160), Vector2(606, 533))
		if p.distance_to(action if drag == 0 else actor) < 60 or p.distance_to(ORIGIN) < 55:
			return
		if drag == 0:
			actor = p
		else:
			action = p
		queue_redraw()

func label(p: Vector2, text: String, size: int, tint: Color, width := -1.0,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(ThemeDB.fallback_font, p, text, align, width, size, tint)

func ray(p: Vector2, reason: int) -> void:
	if reason == Witness.Sight.CLEAR:
		draw_line(ORIGIN, p, MINT, 2.5, true)
	else:
		draw_dashed_line(ORIGIN, p, AMBER, 2.5, 9.0, true, true)

func marker(p: Vector2, color: Color, text: String, square: bool) -> void:
	draw_circle(p, 22, INK, true, -1, true)
	draw_arc(p, 21.0, 0, TAU, 48, color, 1.5, true)
	if square:
		draw_rect(Rect2(p - Vector2(7, 7), Vector2(14, 14)), color)
	else:
		draw_circle(p, 8, color, true, -1, true)
	label(p + Vector2(-44, -31), text, 15, TEXT, 88, HORIZONTAL_ALIGNMENT_CENTER)

func _draw() -> void:
	var report := sample()
	var result := report.reaction()
	draw_rect(Rect2(0, 0, 1120, 704), INK)
	label(Vector2(40, 61), "NPC Witness", 34, TEXT)
	label(Vector2(747, 55), "GODOT  4     /     PERCEPTION LAB", 16, MINT)
	draw_rect(Rect2(40, 99, 608, 482), Color("10232f"))
	for x in range(65, 648, 31):
		draw_line(Vector2(x, 99), Vector2(x, 581), GRID)
	for y in range(107, 581, 31):
		draw_line(Vector2(40, y), Vector2(648, y), GRID)
	var fan := PackedVector2Array([ORIGIN])
	var half := deg_to_rad(sensor.field_of_view * 0.5)
	for i in 81:
		var theta := lerpf(-half, half, i / 80.0)
		fan.append(ORIGIN + Vector2.UP.rotated(theta) * sensor.reach * METER)
	fan.append(ORIGIN)
	draw_colored_polygon(fan, Color(MINT, 0.065))
	draw_polyline(fan, Color(MINT, 0.55), 1.5, true)
	for radius in [2, 4]:
		draw_arc(ORIGIN, radius * METER, -PI/2-half, -PI/2+half, 56, Color(MINT, 0.23), 1, true)
	ray(actor, report.actor)
	ray(action, report.action)
	for wall in walls:
		draw_rect(wall, WALL)
		draw_line(wall.position, wall.position + Vector2(wall.size.x, 0), DIM, 2)
	marker(actor, BLUE, "Actor", false)
	marker(action, AMBER, "Action", true)
	draw_circle(ORIGIN, 19, MINT, true, -1, true)
	draw_colored_polygon(PackedVector2Array([ORIGIN + Vector2(0,-11),
		ORIGIN + Vector2(-9,7), ORIGIN + Vector2(9,7)]), INK)
	label(ORIGIN + Vector2(-60, 44), "Witness", 16, MINT, 120, HORIZONTAL_ALIGNMENT_CENTER)
	label(Vector2(697, 140), "PREDICTED REACTION", 15, DIM)
	label(Vector2(696, 190), RESULTS[result], 33, MINT)
	for i in 2:
		label(Vector2(698, 230 + 26*i), CAPTIONS[result][i], 19, TEXT)
	for i in 2:
		var reason: int = [report.actor, report.action][i]
		var y := 325 + 55 * i
		draw_line(Vector2(698, y - 33), Vector2(1078, y - 33), GRID, 1)
		label(Vector2(698, y), ["Actor", "Action"][i], 18, DIM)
		label(Vector2(880, y), SIGHTS[reason], 18, MINT if reason == 0 else AMBER, 198, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(698, 405), Vector2(1078, 405), GRID, 1)
	label(Vector2(698, 450), "100° view  /  6 m range", 18, TEXT)
	label(Vector2(698, 497), "Drag the circle or square to test sight.", 17, DIM)
	label(Vector2(698, 526), "Press 1–4 to switch the walls.", 17, DIM)
	label(Vector2(698, 555), "Press R to reset the scene.", 17, DIM)
	for i in 4:
		var rect := button(i)
		draw_rect(rect, MINT if i == mode else GRID)
		label(rect.position + Vector2(0, 33), str(i+1) + "     " + MODES[i], 18,
			INK if i == mode else TEXT, rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)

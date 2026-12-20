extends Node3D
## Tiny Roads — prototype.
## Tap a tile to rotate it 90°. Connect every road so there are no loose ends.

const N := 4
const TILE := 2.0
# Directions: 0 = north (-z), 1 = east (+x), 2 = south (+z), 3 = west (-x)
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

var base_mask: Array[int] = []
var rot: Array[int] = []
var vis_angle: Array[float] = []
var pivots: Array[Node3D] = []
var road_meshes: Array = []
var spin_tweens: Array = []
var source := 0
var moves := 0
var level := 1
var solved := false
var rng := RandomNumberGenerator.new()

var camera: Camera3D
var board: Node3D
var info_label: Label
var win_label: Label
var next_button: Button

var mat_grass: StandardMaterial3D
var mat_road: StandardMaterial3D
var mat_road_on: StandardMaterial3D
var mat_wall: StandardMaterial3D
var mat_roof: StandardMaterial3D
var mat_sand: StandardMaterial3D
var mat_water: StandardMaterial3D


func _ready() -> void:
	rng.randomize()
	if "--selftest" in OS.get_cmdline_user_args():
		_selftest()
		get_tree().quit()
		return
	_make_materials()
	_make_world()
	_make_ui()
	_new_level()


# ---------- puzzle logic ----------

func _neighbor(c: int, d: int) -> int:
	var p: Vector2i = Vector2i(c % N, c / N) + DIRS[d]
	if p.x < 0 or p.y < 0 or p.x >= N or p.y >= N:
		return -1
	return p.y * N + p.x


func _rotmask(m: int, r: int) -> int:
	for _i in r:
		m = ((m << 1) | (m >> 3)) & 15
	return m


func _current(i: int) -> int:
	return _rotmask(base_mask[i], rot[i])


func _degree(m: int) -> int:
	var n := 0
	for d in 4:
		if m & (1 << d):
			n += 1
	return n


## Random spanning tree over the whole grid (randomized Prim). Always solvable.
func _generate_tree() -> Array[int]:
	var masks: Array[int] = []
	masks.resize(N * N)
	masks.fill(0)
	var visited := {}
	var frontier: Array = []
	var start := rng.randi_range(0, N * N - 1)
	visited[start] = true
	for d in 4:
		frontier.append([start, d])
	while frontier.size() > 0:
		var k := rng.randi_range(0, frontier.size() - 1)
		var item: Array = frontier[k]
		frontier.remove_at(k)
		var c: int = item[0]
		var d: int = item[1]
		var nc := _neighbor(c, d)
		if nc < 0 or visited.has(nc):
			continue
		visited[nc] = true
		masks[c] |= 1 << d
		masks[nc] |= 1 << ((d + 2) % 4)
		for d2 in 4:
			frontier.append([nc, d2])
	return masks


## Cells reachable from s through roads that match on both sides.
func _connected_from(s: int) -> Array[int]:
	var order: Array[int] = [s]
	var seen := {s: true}
	var q := 0
	while q < order.size():
		var c := order[q]
		q += 1
		var m := _current(c)
		for d in 4:
			if not (m & (1 << d)):
				continue
			var nc := _neighbor(c, d)
			if nc < 0 or seen.has(nc):
				continue
			if _current(nc) & (1 << ((d + 2) % 4)):
				seen[nc] = true
				order.append(nc)
	return order


func _is_solved() -> bool:
	for i in N * N:
		var m := _current(i)
		for d in 4:
			if m & (1 << d):
				var nc := _neighbor(i, d)
				if nc < 0:
					return false
				if not (_current(nc) & (1 << ((d + 2) % 4))):
					return false
	return _connected_from(0).size() == N * N


func _setup_puzzle() -> void:
	base_mask = _generate_tree()
	rot.resize(N * N)
	while true:
		for i in N * N:
			rot[i] = rng.randi_range(0, 3)
		if not _is_solved():
			break
	source = 0
	for i in N * N:
		if _degree(base_mask[i]) == 1:
			source = i
			break


# ---------- level building ----------

func _new_level() -> void:
	for c in board.get_children():
		c.queue_free()
	pivots.clear()
	road_meshes.clear()
	spin_tweens.clear()
	vis_angle.clear()
	_setup_puzzle()
	for i in N * N:
		_build_tile(i)
	moves = 0
	solved = false
	win_label.visible = false
	next_button.visible = false
	_refresh()


func _cell_pos(i: int) -> Vector3:
	var x := i % N
	var y := i / N
	return Vector3((x - (N - 1) / 2.0) * TILE, 0.0, (y - (N - 1) / 2.0) * TILE)


func _build_tile(i: int) -> void:
	var pivot := Node3D.new()
	board.add_child(pivot)
	pivot.position = _cell_pos(i)
	var angle := -PI / 2.0 * rot[i]
	pivot.rotation.y = angle
	_box(Vector3(1.9, 0.4, 1.9), mat_grass, Vector3(0, -0.2, 0), pivot)
	var roads: Array = []
	roads.append(_box(Vector3(0.62, 0.08, 0.62), mat_road, Vector3(0, 0.04, 0), pivot))
	var m := base_mask[i]
	for d in 4:
		if m & (1 << d):
			var dv: Vector2i = DIRS[d]
			var size := Vector3(0.62, 0.08, 0.7) if dv.x == 0 else Vector3(0.7, 0.08, 0.62)
			roads.append(_box(size, mat_road, Vector3(dv.x * 0.65, 0.04, dv.y * 0.65), pivot))
	if _degree(m) == 1:
		_make_house(_cell_pos(i))
	pivots.append(pivot)
	road_meshes.append(roads)
	vis_angle.append(angle)
	spin_tweens.append(null)


func _make_house(pos: Vector3) -> void:
	var house := Node3D.new()
	board.add_child(house)
	house.position = pos
	_box(Vector3(0.6, 0.55, 0.6), mat_wall, Vector3(0, 0.35, 0), house)
	var roof := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.78, 0.4, 0.78)
	roof.mesh = prism
	roof.material_override = mat_roof
	roof.position = Vector3(0, 0.82, 0)
	house.add_child(roof)


func _refresh() -> void:
	var lit := {}
	for c in _connected_from(source):
		lit[c] = true
	for i in N * N:
		var mat := mat_road_on if lit.has(i) else mat_road
		for mi in road_meshes[i]:
			(mi as MeshInstance3D).material_override = mat
	info_label.text = "Level %d      Moves: %d" % [level, moves]
	if not solved and _is_solved():
		_on_win()


# ---------- input ----------

func _unhandled_input(event: InputEvent) -> void:
	if solved:
		return
	# Touch is emulated as a mouse click by default, so one handler covers both.
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var from := camera.project_ray_origin(mb.position)
	var dir := camera.project_ray_normal(mb.position)
	if absf(dir.y) < 0.0001:
		return
	var hit := from + dir * (-from.y / dir.y)
	var x := floori(hit.x / TILE + N / 2.0)
	var y := floori(hit.z / TILE + N / 2.0)
	if x < 0 or y < 0 or x >= N or y >= N:
		return
	_rotate_tile(y * N + x)


func _rotate_tile(i: int) -> void:
	rot[i] = (rot[i] + 1) % 4
	moves += 1
	vis_angle[i] -= PI / 2.0
	var old = spin_tweens[i]
	if old != null and (old as Tween).is_valid():
		(old as Tween).kill()
	var tw := create_tween()
	tw.tween_property(pivots[i], "rotation:y", vis_angle[i], 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	spin_tweens[i] = tw
	_refresh()


func _on_win() -> void:
	solved = true
	var order := _connected_from(source)
	for k in order.size():
		var p: Node3D = pivots[order[k]]
		var tw := create_tween()
		tw.tween_interval(0.25 + k * 0.05)
		tw.tween_property(p, "position:y", 0.35, 0.12).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "position:y", 0.0, 0.2) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	win_label.text = "Level complete!\nMoves: %d" % moves
	var show_tw := create_tween()
	show_tw.tween_interval(0.4 + order.size() * 0.05)
	show_tw.tween_callback(func():
		win_label.visible = true
		next_button.visible = true)


func _on_next() -> void:
	level += 1
	_new_level()


# ---------- scene setup ----------

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m


func _make_materials() -> void:
	mat_grass = _mat(Color(0.36, 0.62, 0.27))
	mat_road = _mat(Color(0.4, 0.39, 0.38))
	mat_road_on = _mat(Color(0.98, 0.8, 0.32))
	mat_wall = _mat(Color(0.96, 0.92, 0.82))
	mat_roof = _mat(Color(0.85, 0.33, 0.27))
	mat_sand = _mat(Color(0.93, 0.84, 0.6))
	mat_water = _mat(Color(0.2, 0.5, 0.72))


func _box(size: Vector3, mat: Material, pos: Vector3, parent: Node) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _make_world() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.42, 0.66, 0.84)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.3
	env_node.environment = env
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	add_child(sun)

	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 50
	add_child(camera)
	camera.position = Vector3(0, 10.5, 7.5)
	camera.look_at(Vector3(0, 0, 0.3), Vector3.UP)

	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	sea.mesh = plane
	sea.material_override = mat_water
	sea.position = Vector3(0, -0.9, 0)
	add_child(sea)

	_box(Vector3(N * TILE + 1.0, 0.8, N * TILE + 1.0), mat_sand, Vector3(0, -0.6, 0), self)

	board = Node3D.new()
	add_child(board)


func _make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 24
	vb.offset_right = -24
	vb.offset_top = 48
	vb.offset_bottom = -64
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(vb)

	info_label = Label.new()
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_label.add_theme_font_size_override("font_size", 40)
	info_label.add_theme_color_override("font_color", Color(0.15, 0.25, 0.35))
	vb.add_child(info_label)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(spacer)

	win_label = Label.new()
	win_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	win_label.add_theme_font_size_override("font_size", 52)
	win_label.add_theme_color_override("font_color", Color(1, 1, 1))
	win_label.add_theme_color_override("font_outline_color", Color(0.15, 0.25, 0.35))
	win_label.add_theme_constant_override("outline_size", 12)
	vb.add_child(win_label)

	next_button = Button.new()
	next_button.text = "Next level"
	next_button.custom_minimum_size = Vector2(0, 110)
	next_button.add_theme_font_size_override("font_size", 44)
	next_button.pressed.connect(_on_next)
	vb.add_child(next_button)


# ---------- headless check ----------

func _selftest() -> void:
	var ok := true
	for t in 500:
		_setup_puzzle()
		# The generated answer must be a valid solution.
		var saved := rot.duplicate()
		for i in N * N:
			rot[i] = 0
		if not _is_solved():
			ok = false
			print("FAIL: answer not solved")
			break
		# The scrambled start must not already be solved.
		rot.assign(saved)
		if _is_solved():
			ok = false
			print("FAIL: scramble already solved")
			break
	print("SELFTEST ", "OK" if ok else "FAILED")

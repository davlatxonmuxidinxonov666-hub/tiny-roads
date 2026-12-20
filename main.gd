extends Node3D
## Tiny Roads — tap a tile to rotate it. Connect every road so there are no loose ends.

const TILE := 2.0
# Directions: 0 = north (-z), 1 = east (+x), 2 = south (+z), 3 = west (-x)
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const RING := 2  # decorative rows around the puzzle
const HOUSES := ["building-small-a", "building-small-b", "building-small-c", "building-small-d"]
const TRUCKS := ["vehicle-truck-red", "vehicle-truck-yellow", "vehicle-truck-green", "vehicle-truck-purple"]
const CAM_PITCH := 68.0  # degrees down from the horizon
const SAVE_PATH := "user://save.cfg"

var GW := 3
var GH := 5
var base_mask: Array[int] = []
var rot: Array[int] = []
var vis_angle: Array[float] = []
var pivots: Array[Node3D] = []
var tile_meshes: Array = []
var spin_tweens: Array = []
var source := 0
var moves := 0
var level := 1
var solved := false
var in_menu := true
var sound_on := true
var rng := RandomNumberGenerator.new()
var demo_win := false

var models := {}
var rig: Node3D
var camera: Camera3D
var cam_distance := 12.0
var zoom := 1.0:
	set(v):
		zoom = v
		if camera:
			_place_camera()
var board: Node3D
var decor: Node3D
var island_sand: MeshInstance3D
var island_earth: MeshInstance3D
var water: ShaderMaterial

var hud: Control
var menu: Control
var level_label: Label
var moves_label: Label
var win_panel: PanelContainer
var win_moves: Label
var play_button: Button
var sound_button: Button
var font: FontFile

var amb: AudioStreamPlayer
var snd_rotate: AudioStreamPlayer
var snd_win: AudioStreamPlayer

var mat_earth: StandardMaterial3D
var mat_earth_dark: StandardMaterial3D
var mat_sand: StandardMaterial3D
var mat_glow: StandardMaterial3D
var mat_white: StandardMaterial3D
var mat_wood: StandardMaterial3D
var mat_smoke: StandardMaterial3D
var mat_frame: StandardMaterial3D
var mat_flag: StandardMaterial3D
var mat_gold: StandardMaterial3D
var flag: Node3D

var clouds: Array = []
var gulls: Array = []
var boats: Array = []


func _ready() -> void:
	rng.randomize()
	var args := OS.get_cmdline_user_args()
	if "--selftest" in args:
		_selftest()
		get_tree().quit()
		return
	demo_win = "--demo-win" in args
	if "--seed" in args:
		rng.seed = 12345
	_load_save()
	_load_assets()
	_make_materials()
	_make_world()
	_make_life()
	_make_ui()
	get_viewport().size_changed.connect(_fit_camera)
	_new_level()
	_show_menu(not ("--game" in args or demo_win))
	if demo_win:
		for i in GW * GH:
			rot[i] = 0
			vis_angle[i] = 0.0
			pivots[i].rotation.y = 0.0
		_refresh()


# ---------- save ----------

func _load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		level = int(cfg.get_value("game", "level", 1))
		sound_on = bool(cfg.get_value("game", "sound", true))


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "level", level)
	cfg.set_value("game", "sound", sound_on)
	cfg.save(SAVE_PATH)


# ---------- puzzle logic ----------

func _size_for_level(lv: int) -> Vector2i:
	if lv <= 2:
		return Vector2i(3, 5)
	if lv <= 6:
		return Vector2i(4, 6)
	return Vector2i(4, 7)


func _neighbor(c: int, d: int) -> int:
	var p: Vector2i = Vector2i(c % GW, c / GW) + DIRS[d]
	if p.x < 0 or p.y < 0 or p.x >= GW or p.y >= GH:
		return -1
	return p.y * GW + p.x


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
	masks.resize(GW * GH)
	masks.fill(0)
	var visited := {}
	var frontier: Array = []
	var start := rng.randi_range(0, GW * GH - 1)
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


## Cells reachable from s through roads that match on both sides, plus the parent of each.
func _bfs(s: int) -> Dictionary:
	var order: Array[int] = [s]
	var parent := {s: -1}
	var q := 0
	while q < order.size():
		var c := order[q]
		q += 1
		var m := _current(c)
		for d in 4:
			if not (m & (1 << d)):
				continue
			var nc := _neighbor(c, d)
			if nc < 0 or parent.has(nc):
				continue
			if _current(nc) & (1 << ((d + 2) % 4)):
				parent[nc] = c
				order.append(nc)
	return {"order": order, "parent": parent}


func _connected_from(s: int) -> Array[int]:
	return _bfs(s)["order"]


func _is_solved() -> bool:
	for i in GW * GH:
		var m := _current(i)
		for d in 4:
			if m & (1 << d):
				var nc := _neighbor(i, d)
				if nc < 0:
					return false
				if not (_current(nc) & (1 << ((d + 2) % 4))):
					return false
	return _connected_from(0).size() == GW * GH


func _setup_puzzle() -> void:
	var sz := _size_for_level(level)
	GW = sz.x
	GH = sz.y
	base_mask = _generate_tree()
	var leaves: Array[int] = []
	for i in GW * GH:
		if _degree(base_mask[i]) == 1:
			leaves.append(i)
	source = leaves[rng.randi_range(0, leaves.size() - 1)]
	rot.resize(GW * GH)
	while true:
		for i in GW * GH:
			rot[i] = rng.randi_range(0, 3)
		rot[source] = 0  # the main house is fixed and already faces its road
		if not _is_solved():
			break


# ---------- level building ----------

func _new_level() -> void:
	for c in board.get_children():
		c.queue_free()
	for c in decor.get_children():
		c.queue_free()
	pivots.clear()
	tile_meshes.clear()
	spin_tweens.clear()
	vis_angle.clear()
	_setup_puzzle()
	for i in GW * GH:
		_build_tile(i)
	_build_ring()
	_build_island()
	_fit_camera()
	moves = 0
	solved = false
	win_panel.visible = false
	_refresh()


func _grid_pos(x: int, y: int) -> Vector3:
	return Vector3((x - (GW - 1) / 2.0) * TILE, 0.0, (y - (GH - 1) / 2.0) * TILE)


func _cell_pos(i: int) -> Vector3:
	return _grid_pos(i % GW, i / GW)


func _model(name: String, parent: Node3D, pos := Vector3.ZERO, rot_y := 0.0, scl := TILE) -> Node3D:
	var n: Node3D = (models[name] as PackedScene).instantiate()
	parent.add_child(n)
	n.position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * scl
	return n


func _block(parent: Node3D, mat: Material) -> void:
	_box(Vector3(TILE - 0.04, 0.6, TILE - 0.04), mat, Vector3(0, -0.31, 0), parent)


## Picks a road model and its turn so that its exits match mask m.
func _road_model_for(m: int) -> Array:
	var options := [["road-straight", 5], ["road-corner", 12], ["road-split", 14], ["road-intersection", 15]]
	for o in options:
		for k in 4:
			if _rotmask(o[1], k) == m:
				return [o[0], k]
	return ["", 0]


func _build_tile(i: int) -> void:
	var pivot := Node3D.new()
	board.add_child(pivot)
	pivot.position = _cell_pos(i)
	var angle := -PI / 2.0 * rot[i]
	pivot.rotation.y = angle
	_block(pivot, mat_frame)
	var m := base_mask[i]
	if i == source:
		_build_main_house(pivot, m)
	elif _degree(m) == 1:
		_build_house_tile(pivot, m)
	else:
		var rm := _road_model_for(m)
		var name: String = rm[0]
		if name == "road-straight" and rng.randf() < 0.35:
			name = "road-straight-lightposts"
		var road := _model(name, pivot, Vector3.ZERO, -PI / 2.0 * rm[1])
		road.scale = Vector3(TILE * 0.96, TILE, TILE * 0.96)
	pivots.append(pivot)
	var list: Array = []
	_collect_meshes(pivot, list)
	tile_meshes.append(list)
	vis_angle.append(angle)
	spin_tweens.append(null)


## A dead end: grass, a short driveway to the edge and a house facing it.
func _build_house_tile(pivot: Node3D, m: int) -> void:
	var d := 0
	for k in 4:
		if m & (1 << k):
			d = k
	var holder := Node3D.new()
	pivot.add_child(holder)
	holder.rotation.y = -PI / 2.0 * d  # local frame where the exit points north
	var g := _model("grass", holder)
	g.scale = Vector3(TILE * 0.96, TILE, TILE * 0.96)
	var stub := _model("road-straight", holder, Vector3(0, 0.14, -TILE * 0.25))
	stub.scale = Vector3(TILE * 0.96, TILE, TILE * 0.5)
	var house := _model(HOUSES[rng.randi_range(0, HOUSES.size() - 1)], holder, Vector3(0, 0, TILE * 0.2), PI, TILE * 0.48)
	_add_smoke(house, Vector3(0.25, 1.5, 0.2))


## The main house: the road network starts here. It cannot be turned.
func _build_main_house(pivot: Node3D, m: int) -> void:
	var d := 0
	for k in 4:
		if m & (1 << k):
			d = k
	var holder := Node3D.new()
	pivot.add_child(holder)
	holder.rotation.y = -PI / 2.0 * d
	var base := _model("pavement", holder)
	base.scale = Vector3(TILE * 0.96, TILE, TILE * 0.96)
	var stub := _model("road-straight", holder, Vector3(0, 0.14, -TILE * 0.25))
	stub.scale = Vector3(TILE * 0.96, TILE, TILE * 0.5)
	var scl := TILE * 0.55
	var main := _model("building-small-b", holder, Vector3(0, 0, TILE * 0.2), PI, scl)
	var tint := StandardMaterial3D.new()
	tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	tint.albedo_color = Color(1.0, 0.82, 0.45)
	var parts: Array = []
	_collect_meshes(main, parts)
	for mi in parts:
		(mi as MeshInstance3D).material_overlay = tint
	var roof := 1.62 * scl
	# Bright red roof so the main house is easy to spot from above.
	_box(Vector3(0.86 * scl, 0.1, 0.86 * scl), mat_flag, Vector3(0, roof + 0.02, TILE * 0.2), holder)
	_box(Vector3(0.5 * scl, 0.12, 0.5 * scl), mat_gold, Vector3(0, roof + 0.1, TILE * 0.2), holder)
	var pole_pos := Vector3(0, roof, TILE * 0.2)
	_box(Vector3(0.06, 1.1, 0.06), mat_white, pole_pos + Vector3(0, 0.55, 0), holder)
	flag = Node3D.new()
	holder.add_child(flag)
	flag.position = pole_pos + Vector3(0.03, 0.9, 0)
	_box(Vector3(0.72, 0.42, 0.04), mat_flag, Vector3(0.36, 0, 0), flag)
	# A soft golden ring on the ground marks the start.
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.8
	tm.outer_radius = 0.9
	tm.rings = 24
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = mat_gold
	ring.position = Vector3(0, 0.16, 0)
	ring.scale = Vector3(1, 0.3, 1)
	holder.add_child(ring)


## Calm frame of trees around the puzzle, so the roads stay easy to read.
func _build_ring() -> void:
	for y in range(-RING, GH + RING):
		for x in range(-RING, GW + RING):
			if x >= 0 and y >= 0 and x < GW and y < GH:
				continue
			var holder := Node3D.new()
			decor.add_child(holder)
			holder.position = _grid_pos(x, y) + Vector3(0, -0.12, 0)
			_block(holder, mat_earth)
			var near := x >= -1 and y >= -1 and x <= GW and y <= GH
			var turn := PI / 2.0 * rng.randi_range(0, 3)
			var r := rng.randf()
			if near and r < 0.5:
				_model("grass", holder, Vector3.ZERO, turn)
			elif r < 0.75:
				_model("grass-trees", holder, Vector3.ZERO, turn)
			else:
				_model("grass-trees-tall", holder, Vector3.ZERO, turn)


func _build_island() -> void:
	var w := (GW + 2 * RING) * TILE
	var h := (GH + 2 * RING) * TILE
	(island_sand.mesh as BoxMesh).size = Vector3(w + 1.4, 0.5, h + 1.4)
	(island_earth.mesh as BoxMesh).size = Vector3(w + 0.4, 2.0, h + 0.4)
	water.set_shader_parameter("island_half", Vector2(w / 2.0 + 0.7, h / 2.0 + 0.7))
	# A thin light frame that separates the puzzle from the decoration.
	var frame := _box(Vector3(GW * TILE + 0.3, 0.5, GH * TILE + 0.3), mat_white, Vector3(0, -0.4, 0), decor)
	frame.name = "Frame"


func _collect_meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_collect_meshes(c, out)


func _refresh() -> void:
	var lit := {}
	for c in _connected_from(source):
		lit[c] = true
	for i in GW * GH:
		var overlay: Material = mat_glow if lit.has(i) else null
		for mi in tile_meshes[i]:
			(mi as MeshInstance3D).material_overlay = overlay
	level_label.text = "LEVEL %d" % level
	moves_label.text = "Moves %d" % moves
	if not solved and _is_solved():
		_on_win()


# ---------- camera ----------

## Frames the puzzle so it fills the phone screen.
func _fit_camera() -> void:
	if camera == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var aspect := vp.y / maxf(vp.x, 1.0)
	var hfov := deg_to_rad(camera.fov)
	var tan_h := tan(hfov / 2.0)
	var tan_v := tan_h * aspect
	var pitch := deg_to_rad(CAM_PITCH)
	var need_w := GW * TILE + 1.6
	var need_h := GH * TILE * sin(pitch) + 1.2
	# Leave room for the top bar and the bottom buttons (about 28% of the screen).
	var d_w := need_w / (2.0 * tan_h)
	var d_h := need_h / (2.0 * tan_v * 0.72)
	cam_distance = maxf(d_w, d_h)
	_place_camera()


func _place_camera() -> void:
	var pitch := deg_to_rad(CAM_PITCH)
	var d := cam_distance * zoom
	# Aim a little south of the centre so the board sits between the bars.
	var target := Vector3(0, 0, 0.025 * d)
	camera.position = target + Vector3(0, sin(pitch), cos(pitch)) * d
	camera.look_at(target, Vector3.UP)


# ---------- input ----------

func _unhandled_input(event: InputEvent) -> void:
	if solved or in_menu:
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
	var hit := from + dir * ((0.05 - from.y) / dir.y)
	var x := floori(hit.x / TILE + GW / 2.0)
	var y := floori(hit.z / TILE + GH / 2.0)
	if x < 0 or y < 0 or x >= GW or y >= GH:
		return
	_rotate_tile(y * GW + x)


func _rotate_tile(i: int) -> void:
	if i == source:
		var w := create_tween()
		var base_angle := vis_angle[i]
		w.tween_property(pivots[i], "rotation:y", base_angle + 0.12, 0.06)
		w.tween_property(pivots[i], "rotation:y", base_angle - 0.12, 0.1)
		w.tween_property(pivots[i], "rotation:y", base_angle, 0.06)
		return
	rot[i] = (rot[i] + 1) % 4
	moves += 1
	vis_angle[i] -= PI / 2.0
	var old = spin_tweens[i]
	if old != null and (old as Tween).is_valid():
		(old as Tween).kill()
	var p := pivots[i]
	var tw := create_tween().set_parallel(true)
	tw.tween_property(p, "rotation:y", vis_angle[i], 0.22) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(p, "position:y", 0.25, 0.08).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(p, "position:y", 0.0, 0.14).set_ease(Tween.EASE_IN)
	spin_tweens[i] = tw
	snd_rotate.pitch_scale = rng.randf_range(0.9, 1.12)
	snd_rotate.play()
	_refresh()


func _on_win() -> void:
	solved = true
	var res := _bfs(source)
	var order: Array[int] = res["order"]
	var parent: Dictionary = res["parent"]
	for k in order.size():
		var p: Node3D = pivots[order[k]]
		var tw := create_tween()
		tw.tween_interval(0.3 + k * 0.04)
		tw.tween_property(p, "position:y", 0.4, 0.12).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "position:y", 0.0, 0.25) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	snd_win.play()
	_confetti()
	var targets: Array[int] = []
	for c in order:
		if c != source and _degree(base_mask[c]) == 1:
			targets.append(c)
	targets.shuffle()
	var start_delay := 0.4 + order.size() * 0.04
	for t in mini(targets.size(), 3):
		var path: Array[int] = []
		var c: int = targets[t]
		while c != -1:
			path.push_front(c)
			c = parent[c]
		_drive_truck(path, TRUCKS[t % TRUCKS.size()], start_delay + t * 0.6)
	win_moves.text = "Moves: %d" % moves
	level += 1
	_save()
	var show_tw := create_tween()
	show_tw.tween_interval(start_delay + 1.6)
	show_tw.tween_callback(func():
		win_panel.visible = true
		win_panel.scale = Vector2(0.6, 0.6)
		win_panel.pivot_offset = win_panel.size / 2.0
		create_tween().tween_property(win_panel, "scale", Vector2.ONE, 0.35) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))


func _drive_truck(path: Array[int], model: String, delay: float) -> void:
	if path.size() < 2:
		return
	var holder := Node3D.new()
	board.add_child(holder)
	var truck := _model(model, holder, Vector3.ZERO, 0.0, 0.32)
	truck.rotation.y = PI
	var p0 := _cell_pos(path[0]) + Vector3(0, 0.05, 0)
	var p1 := _cell_pos(path[1]) + Vector3(0, 0.05, 0)
	holder.position = p0
	holder.rotation.y = atan2(-(p1.x - p0.x), -(p1.z - p0.z))
	holder.visible = false
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func(): holder.visible = true)
	for k in range(1, path.size()):
		var target := _cell_pos(path[k]) + Vector3(0, 0.05, 0)
		var prev := _cell_pos(path[k - 1]) + Vector3(0, 0.05, 0)
		var yaw := atan2(-(target.x - prev.x), -(target.z - prev.z))
		tw.tween_property(holder, "rotation:y", yaw, 0.12)
		tw.tween_property(holder, "position", target, 0.45)


func _click() -> void:
	snd_rotate.pitch_scale = 1.3
	snd_rotate.play()


func _on_next() -> void:
	_click()
	_new_level()


func _on_restart() -> void:
	_click()
	if solved:
		return
	_new_level()


# ---------- menu ----------

func _show_menu(show_it: bool) -> void:
	in_menu = show_it
	menu.visible = show_it
	hud.visible = not show_it
	if show_it:
		play_button.text = "PLAY  ·  Level %d" % level
		win_panel.visible = false
		create_tween().tween_property(self, "zoom", 1.7, 0.6).set_trans(Tween.TRANS_SINE)
	else:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(rig, "rotation:y", 0.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "zoom", 1.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _on_play() -> void:
	_click()
	if solved:
		_new_level()
	rig.rotation.y = fmod(rig.rotation.y, TAU)
	if rig.rotation.y > PI:
		rig.rotation.y -= TAU
	_show_menu(false)


func _on_menu() -> void:
	_click()
	_show_menu(true)


func _on_sound() -> void:
	sound_on = not sound_on
	_apply_sound()
	_save()
	_click()


func _apply_sound() -> void:
	AudioServer.set_bus_mute(0, not sound_on)
	if sound_button:
		sound_button.text = "Sound: ON" if sound_on else "Sound: OFF"


# ---------- assets and materials ----------

func _load_assets() -> void:
	var city := ["road-straight", "road-straight-lightposts", "road-corner", "road-split",
		"road-intersection", "grass", "grass-trees", "grass-trees-tall", "pavement"]
	city.append_array(HOUSES)
	for n in city:
		models[n] = load("res://assets/city/%s.glb" % n)
	for n in TRUCKS:
		models[n] = load("res://assets/vehicles/%s.glb" % n)
	font = load("res://assets/fonts/lilita_one_regular.ttf")


func _mat(c: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _make_materials() -> void:
	mat_earth = _mat(Color(0.55, 0.38, 0.25))
	mat_earth_dark = _mat(Color(0.4, 0.27, 0.18))
	mat_sand = _mat(Color(0.96, 0.86, 0.62))
	mat_white = _mat(Color(0.97, 0.96, 0.92))
	mat_frame = _mat(Color(0.85, 0.82, 0.76))
	mat_wood = _mat(Color(0.62, 0.4, 0.24))
	mat_flag = _mat(Color(0.9, 0.2, 0.2))
	mat_gold = _mat(Color(1.0, 0.8, 0.25))
	mat_gold.emission_enabled = true
	mat_gold.emission = Color(1.0, 0.75, 0.2)
	mat_gold.emission_energy_multiplier = 0.6
	mat_smoke = _mat(Color(0.92, 0.92, 0.95))
	mat_smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_smoke.vertex_color_use_as_albedo = true
	mat_glow = StandardMaterial3D.new()
	mat_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat_glow.albedo_color = Color(1.0, 1.0, 0.85, 0.1)


func _box(size: Vector3, mat: Material, pos: Vector3, parent: Node) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _sphere(r: float, mat: Material, pos: Vector3, parent: Node) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 8
	sm.rings = 4
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


# ---------- world ----------

func _make_world() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.33, 0.45)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.85, 1.0)
	env.ambient_light_energy = 0.32
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.9
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.08
	env_node.environment = env
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -38, 0)
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0
	add_child(sun)

	rig = Node3D.new()
	add_child(rig)
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 30
	rig.add_child(camera)

	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(90, 90)
	plane.subdivide_width = 140
	plane.subdivide_depth = 140
	sea.mesh = plane
	water = ShaderMaterial.new()
	water.shader = load("res://water.gdshader")
	sea.material_override = water
	sea.position = Vector3(0, -0.72, 0)
	add_child(sea)

	island_sand = _box(Vector3.ONE, mat_sand, Vector3(0, -0.8, 0), self)
	island_earth = _box(Vector3.ONE, mat_earth_dark, Vector3(0, -1.9, 0), self)

	board = Node3D.new()
	add_child(board)
	decor = Node3D.new()
	add_child(decor)

	amb = AudioStreamPlayer.new()
	var amb_stream: AudioStream = load("res://assets/sounds/ambience.ogg")
	if amb_stream is AudioStreamOggVorbis:
		(amb_stream as AudioStreamOggVorbis).loop = true
	amb.stream = amb_stream
	amb.volume_db = -16.0
	amb.autoplay = true
	add_child(amb)
	snd_rotate = AudioStreamPlayer.new()
	snd_rotate.stream = load("res://assets/sounds/rotate.ogg")
	add_child(snd_rotate)
	snd_win = AudioStreamPlayer.new()
	snd_win.stream = load("res://assets/sounds/placement-c.ogg")
	add_child(snd_win)


func _add_smoke(parent: Node3D, local_pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	parent.add_child(p)
	p.position = local_pos
	p.amount = 5
	p.lifetime = 2.4
	p.preprocess = 2.4
	var puff := SphereMesh.new()
	puff.radius = 0.1
	puff.height = 0.2
	puff.radial_segments = 6
	puff.rings = 3
	puff.material = mat_smoke
	p.mesh = puff
	p.direction = Vector3(0.3, 1, 0)
	p.spread = 12.0
	p.gravity = Vector3(0.15, 0.25, 0)
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 0.4
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(0.5, 1.0))
	curve.add_point(Vector2(1, 1.4))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.8))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = grad


## Small clouds, seagulls and sailboats around the island.
func _make_life() -> void:
	var cloud_mat := _mat(Color(1, 1, 1))
	var cloud_spots := [Vector3(-14, 2.5, -14), Vector3(10, 3.0, -17), Vector3(-6, 2.0, 16), Vector3(15, 2.5, 13)]
	for spot in cloud_spots:
		var c := Node3D.new()
		add_child(c)
		c.position = spot
		for k in 4:
			var r := rng.randf_range(0.5, 0.9)
			var s := _sphere(r, cloud_mat, Vector3(k * 0.7 - 1.0, rng.randf_range(-0.15, 0.2), rng.randf_range(-0.3, 0.3)), c)
			s.scale = Vector3(1, 0.6, 0.8)
		clouds.append({"node": c, "speed": rng.randf_range(0.3, 0.5)})

	for k in 3:
		var g := Node3D.new()
		add_child(g)
		_box(Vector3(0.12, 0.08, 0.34), mat_white, Vector3.ZERO, g)
		var wl := Node3D.new()
		g.add_child(wl)
		_box(Vector3(0.5, 0.02, 0.16), mat_white, Vector3(-0.25, 0, 0), wl)
		var wr := Node3D.new()
		g.add_child(wr)
		_box(Vector3(0.5, 0.02, 0.16), mat_white, Vector3(0.25, 0, 0), wr)
		gulls.append({"node": g, "wl": wl, "wr": wr, "r": rng.randf_range(10.0, 13.0),
			"h": rng.randf_range(2.5, 3.5), "a": rng.randf() * TAU, "speed": rng.randf_range(0.2, 0.32)})

	for k in 2:
		var b := Node3D.new()
		add_child(b)
		_box(Vector3(0.5, 0.22, 1.2), mat_wood, Vector3(0, 0.05, 0), b)
		_box(Vector3(0.44, 0.06, 1.1), mat_white, Vector3(0, 0.18, 0), b)
		_box(Vector3(0.05, 1.3, 0.05), mat_wood, Vector3(0, 0.8, 0.05), b)
		var sail := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.8, 1.1, 0.02)
		pm.left_to_right = 0.0
		sail.mesh = pm
		sail.material_override = mat_white
		sail.position = Vector3(0, 0.85, 0.08)
		sail.rotation.y = PI / 2.0
		b.add_child(sail)
		boats.append({"node": b, "r": 13.0 + k * 2.5, "a": k * PI + 0.6, "speed": 0.04 + k * 0.015})


func _process(delta: float) -> void:
	if rig == null:
		return
	var t := Time.get_ticks_msec() / 1000.0
	if in_menu:
		rig.rotation.y += delta * 0.12
	if is_instance_valid(flag):
		flag.rotation.y = sin(t * 3.0) * 0.35
	for c in clouds:
		var n: Node3D = c["node"]
		n.position.x += c["speed"] * delta
		if n.position.x > 22.0:
			n.position.x = -22.0
	for g in gulls:
		g["a"] += g["speed"] * delta
		var n: Node3D = g["node"]
		var a: float = g["a"]
		var r: float = g["r"]
		n.position = Vector3(cos(a) * r, g["h"] + sin(t * 0.8 + r) * 0.3, sin(a) * r)
		n.rotation.y = -a
		var flap := sin(t * 7.0 + r) * 0.5
		(g["wl"] as Node3D).rotation.z = flap
		(g["wr"] as Node3D).rotation.z = -flap
	for b in boats:
		b["a"] += b["speed"] * delta
		var n: Node3D = b["node"]
		var a: float = b["a"]
		var r: float = b["r"]
		var p := Vector3(cos(a) * r, -0.72, sin(a) * r)
		p.y += sin(p.x * 0.55 + t * 1.1) * 0.07 + sin(p.z * 0.75 - t * 0.85) * 0.06
		n.position = p
		n.rotation.y = -a
		n.rotation.z = sin(t * 1.3 + r) * 0.06


func _confetti() -> void:
	var p := CPUParticles3D.new()
	add_child(p)
	p.position = Vector3(0, 1.0, 0)
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 80
	p.lifetime = 2.2
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.08)
	var qm := StandardMaterial3D.new()
	qm.vertex_color_use_as_albedo = true
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = qm
	p.mesh = q
	p.direction = Vector3.UP
	p.spread = 55.0
	p.initial_velocity_min = 6.0
	p.initial_velocity_max = 9.0
	p.gravity = Vector3(0, -7, 0)
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.damping_min = 1.0
	p.damping_max = 2.0
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.35, 0.4))
	grad.set_color(1, Color(0.3, 0.7, 1.0))
	grad.add_point(0.33, Color(1.0, 0.85, 0.2))
	grad.add_point(0.66, Color(0.4, 0.9, 0.4))
	p.color_initial_ramp = grad
	p.emitting = true
	get_tree().create_timer(3.0).timeout.connect(p.queue_free)


# ---------- UI ----------

func _panel_style(bg: Color, radius := 28) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.content_margin_left = 28
	s.content_margin_right = 28
	s.content_margin_top = 14
	s.content_margin_bottom = 14
	s.shadow_color = Color(0, 0, 0, 0.18)
	s.shadow_size = 8
	s.shadow_offset = Vector2(0, 4)
	return s


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, bg: Color, size: int, min_size: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", size)
	var fg := Color.WHITE if bg.get_luminance() < 0.7 else Color(0.16, 0.3, 0.45)
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(st, fg)
	b.add_theme_stylebox_override("normal", _panel_style(bg, 32))
	b.add_theme_stylebox_override("hover", _panel_style(bg.lightened(0.08), 32))
	b.add_theme_stylebox_override("pressed", _panel_style(bg.darkened(0.12), 32))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(cb)
	return b


func _full(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	_full(root)
	layer.add_child(root)

	# --- in-game HUD ---
	hud = Control.new()
	_full(hud)
	root.add_child(hud)

	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 28
	top.offset_right = -28
	top.offset_top = 70
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(top)
	var lp := PanelContainer.new()
	lp.add_theme_stylebox_override("panel", _panel_style(Color(1, 1, 1, 0.92)))
	lp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	level_label = _label("LEVEL 1", 44, Color(0.16, 0.3, 0.45))
	lp.add_child(level_label)
	top.add_child(lp)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(gap)
	var mp := PanelContainer.new()
	mp.add_theme_stylebox_override("panel", _panel_style(Color(1, 1, 1, 0.92)))
	mp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	moves_label = _label("Moves 0", 44, Color(0.16, 0.3, 0.45))
	mp.add_child(moves_label)
	top.add_child(mp)

	var bottom := HBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 40
	bottom.offset_right = -40
	bottom.offset_top = -170
	bottom.offset_bottom = -60
	bottom.add_theme_constant_override("separation", 28)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(bottom)
	var mb := _button("Menu", Color(1, 1, 1, 0.92), 42, Vector2(0, 100), _on_menu)
	mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(mb)
	var rb := _button("Restart", Color(1, 1, 1, 0.92), 42, Vector2(0, 100), _on_restart)
	rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(rb)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	center.offset_top = -520
	center.offset_bottom = -40
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(center)
	win_panel = PanelContainer.new()
	var ws := _panel_style(Color(1, 1, 1, 0.97), 40)
	ws.content_margin_left = 56
	ws.content_margin_right = 56
	ws.content_margin_top = 40
	ws.content_margin_bottom = 40
	win_panel.add_theme_stylebox_override("panel", ws)
	center.add_child(win_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	win_panel.add_child(vb)
	vb.add_child(_label("Island connected!", 60, Color(0.95, 0.55, 0.2)))
	win_moves = _label("Moves: 0", 40, Color(0.3, 0.38, 0.45))
	vb.add_child(win_moves)
	vb.add_child(_button("Next level", Color(0.36, 0.75, 0.35), 48, Vector2(400, 110), _on_next))
	win_panel.visible = false

	# --- main menu ---
	menu = Control.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(menu)
	var shade := ColorRect.new()
	_full(shade)
	shade.color = Color(0.05, 0.15, 0.25, 0.25)
	menu.add_child(shade)
	var mv := VBoxContainer.new()
	mv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mv.offset_left = 60
	mv.offset_right = -60
	mv.offset_top = 180
	mv.offset_bottom = -140
	mv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mv.add_theme_constant_override("separation", 28)
	menu.add_child(mv)
	var title := _label("Tiny Roads", 130, Color(1, 1, 1))
	title.add_theme_color_override("font_outline_color", Color(0.12, 0.3, 0.48))
	title.add_theme_constant_override("outline_size", 26)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.3))
	title.add_theme_constant_override("shadow_offset_y", 10)
	mv.add_child(title)
	var sub := _label("Connect the island", 46, Color(1, 1, 1))
	sub.add_theme_color_override("font_outline_color", Color(0.12, 0.3, 0.48))
	sub.add_theme_constant_override("outline_size", 14)
	mv.add_child(sub)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mv.add_child(spacer)
	play_button = _button("PLAY", Color(0.36, 0.75, 0.35), 62, Vector2(0, 150), _on_play)
	mv.add_child(play_button)
	sound_button = _button("Sound: ON", Color(1, 1, 1, 0.92), 44, Vector2(0, 110), _on_sound)
	mv.add_child(sound_button)
	_apply_sound()


# ---------- headless check ----------

func _selftest() -> void:
	var ok := true
	for lv in [1, 3, 8]:
		level = lv
		for t in 300:
			_setup_puzzle()
			var saved := rot.duplicate()
			for i in GW * GH:
				rot[i] = 0
			if not _is_solved():
				ok = false
				print("FAIL: answer not solved")
				break
			for i in GW * GH:
				if _degree(base_mask[i]) > 1 and _road_model_for(base_mask[i])[0] == "":
					ok = false
					print("FAIL: no road model for mask ", base_mask[i])
			rot.assign(saved)
			if _is_solved():
				ok = false
				print("FAIL: scramble already solved")
				break
	print("SELFTEST ", "OK" if ok else "FAILED")

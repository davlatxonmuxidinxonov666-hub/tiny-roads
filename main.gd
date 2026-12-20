extends Node3D
## Tiny Roads — tap a tile to rotate it. Connect every house to the main house.

const TILE := 2.0
# Directions: 0 = north (-z), 1 = east (+x), 2 = south (+z), 3 = west (-x)
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const HOUSES := ["building-small-a", "building-small-b", "building-small-c", "building-small-d"]
## Model heights (in model units) so a roof can sit on top.
const HEIGHTS := {"building-small-a": 0.95, "building-small-b": 1.6265, "building-small-c": 1.75,
	"building-small-d": 1.0, "building-garage": 0.55}
const ROOF_COLORS := [Color(0.08, 0.3, 0.85), Color(0.1, 0.55, 0.15), Color(0.42, 0.14, 0.72), Color(0.95, 0.38, 0.02)]
const TRUCKS := ["vehicle-truck-red", "vehicle-truck-yellow", "vehicle-truck-green", "vehicle-truck-purple"]
const CAM_PITCH := 68.0
const SAVE_PATH := "user://save.cfg"
const ROAD_W := 0.8
const ROAD_Y := 0.125
const HINT_PRICE := 30
const HOME_W := 4
const HOME_H := 3
const HOME_ITEMS := ["grass-trees", "building-small-a", "grass-trees-tall", "pavement-fountain",
	"building-small-b", "grass-trees", "building-small-c", "building-garage",
	"grass-trees-tall", "building-small-d", "pavement", "pavement-fountain"]
const SEA_DARK := Color(0.05, 0.22, 0.34)

## All texts in three languages.
const TEXT := {
	"subtitle": ["Connect the island", "Соедини остров", "Orolni bog'la"],
	"play": ["PLAY  ·  Level %d", "ИГРАТЬ  ·  Уровень %d", "O'YNASH  ·  %d-daraja"],
	"daily": ["Daily puzzle  ·  streak %d", "Задача дня  ·  серия %d", "Kunlik jumboq  ·  seriya %d"],
	"daily_done": ["Daily puzzle: done  ·  streak %d", "Задача дня решена  ·  серия %d", "Kunlik jumboq yechildi  ·  seriya %d"],
	"my_island": ["My island", "Мой остров", "Mening orolim"],
	"sound": ["Sound", "Звук", "Ovoz"],
	"vibro": ["Vibration", "Вибро", "Tebranish"],
	"coins_menu": ["Coins: %d", "Монеты: %d", "Tangalar: %d"],
	"level": ["LEVEL %d", "УРОВЕНЬ %d", "%d-DARAJA"],
	"daily_short": ["DAILY", "ЗАДАЧА ДНЯ", "KUNLIK"],
	"moves": ["Moves %d", "Ходы %d", "Yurish %d"],
	"coins": ["Coins %d", "Монеты %d", "Tanga %d"],
	"menu": ["Menu", "Меню", "Menyu"],
	"hint": ["Hint (%d)", "Совет (%d)", "Yordam (%d)"],
	"hint_buy": ["Hint · %d coins", "Совет · %d", "Yordam · %d"],
	"restart": ["Restart", "Заново", "Qaytadan"],
	"win": ["Island connected!", "Остров соединён!", "Orol bog'landi!"],
	"win_daily": ["Daily puzzle solved!", "Задача дня решена!", "Kunlik jumboq yechildi!"],
	"next": ["Next level", "Дальше", "Keyingisi"],
	"win_info": ["Moves: %d   ·   +%d coins", "Ходы: %d   ·   +%d монет", "Yurish: %d   ·   +%d tanga"],
	"streak": ["Streak: %d days  ·  +1 hint", "Серия: %d дн.  ·  +1 подсказка", "Seriya: %d kun  ·  +1 yordam"],
	"tutorial": ["Tap tiles to turn them.\nConnect every house to the main house!",
		"Нажимай на плитки, чтобы повернуть.\nСоедини все дома с главным домом!",
		"Plitkani burish uchun bosing.\nHamma uylarni bosh uyga ulang!"],
	"built": ["Built %d / %d   ·   Coins %d", "Построено %d / %d   ·   Монеты %d", "Qurildi %d / %d   ·   Tanga %d"],
	"build": ["Build next  ·  %d coins", "Построить  ·  %d монет", "Qurish  ·  %d tanga"],
	"need": ["Need %d coins. Solve levels to earn more!", "Нужно %d монет. Проходи уровни!", "%d tanga kerak. Darajalarni o'ting!"],
	"complete": ["Your island is complete!\nNew islands are coming soon.", "Остров построен!\nСкоро новые острова.", "Orol qurib bo'lindi!\nTez orada yangi orollar."],
	"back": ["Back", "Назад", "Orqaga"],
}
const LANGS := ["EN", "RU", "UZ"]

var GW := 3
var GH := 6
var base_mask: Array[int] = []
var rot: Array[int] = []
var vis_angle: Array[float] = []
var pivots: Array[Node3D] = []
var tile_meshes: Array = []
var spin_tweens: Array = []
var houses := {}             # tile index -> house record
var source := 0
var moves := 0
var solved := false
var mode := "menu"
var daily := false
var rng := RandomNumberGenerator.new()
var demo_win := false
var _best_moves := 0
var _building := false

# saved progress
var level := 1
var coins := 0
var hints := 3
var home_built := 0
var sound_on := true
var vibro_on := true
var lang := 0
var daily_done := ""
var daily_streak := 0

var models := {}
var house_shaders := {}      # texture -> nothing; we keep one shader resource
var house_shader: Shader
var rig: Node3D
var camera: Camera3D
var cam_distance := 12.0
var zoom := 1.0:
	set(v):
		zoom = v
		if camera:
			_place_camera()
var view_w := 3
var view_h := 6
var board: Node3D
var home: Node3D
var island_sand: MeshInstance3D
var island_earth: MeshInstance3D
var water: ShaderMaterial
var env: Environment

var hud: Control
var menu: Control
var island_ui: Control
var fade: ColorRect
var level_label: Label
var moves_label: Label
var coins_label: Label
var menu_coins: Label
var subtitle_label: Label
var hint_button: Button
var menu_button: Button
var restart_button: Button
var win_panel: PanelContainer
var win_title: Label
var win_info: Label
var win_stars: HBoxContainer
var next_button: Button
var play_button: Button
var daily_button: Button
var island_button: Button
var sound_button: Button
var vibro_button: Button
var lang_button: Button
var build_button: Button
var back_button: Button
var island_title: Label
var home_info: Label
var tutorial_label: Label
var pointer: Control
var pointer_tile := -1
var font: Font

var music: AudioStreamPlayer
var snd_rotate: AudioStreamPlayer
var snd_win: AudioStreamPlayer
var snd_link: AudioStreamPlayer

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
var mat_asphalt: StandardMaterial3D
var mat_curb: StandardMaterial3D
var flag: Node3D

var gulls: Array = []
var boats: Array = []


# ---------- small UI pieces ----------

class StarIcon extends Control:
	var filled := true
	func _init(f: bool) -> void:
		filled = f
		custom_minimum_size = Vector2(96, 96)
	func _draw() -> void:
		var c := size / 2.0
		var pts := PackedVector2Array()
		for i in 10:
			var r := 44.0 if i % 2 == 0 else 19.0
			var a := -PI / 2.0 + i * PI / 5.0
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(pts, Color(1.0, 0.76, 0.12) if filled else Color(0.82, 0.84, 0.88))


class RingMark extends Control:
	func _draw() -> void:
		draw_arc(Vector2.ZERO, 70.0, 0.0, TAU, 48, Color(1, 1, 1, 0.95), 10.0, true)
		draw_arc(Vector2.ZERO, 70.0, 0.0, TAU, 48, Color(1.0, 0.7, 0.15, 0.9), 5.0, true)


func t(key: String) -> String:
	return TEXT[key][lang]


func _ready() -> void:
	rng.randomize()
	var args := OS.get_cmdline_user_args()
	if "--selftest" in args:
		_selftest()
		get_tree().quit()
		return
	demo_win = "--demo-win" in args
	_load_save()
	if "--fresh" in args:
		level = 1
		coins = 0
		hints = 3
		home_built = 0
	if "--rich" in args:
		coins = 400
		home_built = 6
	for a in args:
		if a.begins_with("--lang="):
			lang = maxi(0, LANGS.find(a.substr(7).to_upper()))
	_load_assets()
	_make_materials()
	_make_world()
	if "--icon" in args:
		_render_icon()
		return
	_make_life()
	_make_ui()
	_build_home()
	get_viewport().size_changed.connect(_fit_camera)
	if "--game" in args or demo_win:
		_start_game(false)
		if demo_win:
			for i in GW * GH:
				rot[i] = 0
				vis_angle[i] = 0.0
				pivots[i].rotation.y = 0.0
			_refresh()
	elif "--island" in args:
		_show_island()
	else:
		_show_menu()
	fade.color.a = 1.0
	create_tween().tween_property(fade, "color:a", 0.0, 0.5)


# ---------- save ----------

func _load_save() -> void:
	var cfg := ConfigFile.new()
	var sys_lang := OS.get_locale_language()
	lang = 1 if sys_lang == "ru" else (2 if sys_lang == "uz" else 0)
	if cfg.load(SAVE_PATH) == OK:
		level = int(cfg.get_value("game", "level", 1))
		coins = int(cfg.get_value("game", "coins", 0))
		hints = int(cfg.get_value("game", "hints", 3))
		home_built = int(cfg.get_value("game", "home_built", 0))
		sound_on = bool(cfg.get_value("game", "sound", true))
		vibro_on = bool(cfg.get_value("game", "vibro", true))
		lang = int(cfg.get_value("game", "lang", lang))
		daily_done = str(cfg.get_value("game", "daily_done", ""))
		daily_streak = int(cfg.get_value("game", "daily_streak", 0))


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "level", level)
	cfg.set_value("game", "coins", coins)
	cfg.set_value("game", "hints", hints)
	cfg.set_value("game", "home_built", home_built)
	cfg.set_value("game", "sound", sound_on)
	cfg.set_value("game", "vibro", vibro_on)
	cfg.set_value("game", "lang", lang)
	cfg.set_value("game", "daily_done", daily_done)
	cfg.set_value("game", "daily_streak", daily_streak)
	cfg.save(SAVE_PATH)


func _today() -> String:
	return Time.get_date_string_from_system()


func _yesterday() -> String:
	var tm := Time.get_unix_time_from_datetime_string(_today() + "T12:00:00")
	return Time.get_date_string_from_unix_time(int(tm) - 86400)


func _buzz(ms: int) -> void:
	if vibro_on:
		Input.vibrate_handheld(ms)


# ---------- puzzle logic ----------

func _size_for_level(lv: int) -> Vector2i:
	if lv <= 3:
		return Vector2i(3, 6)
	if lv <= 8:
		return Vector2i(4, 7)
	return Vector2i(4, 8)


## How many tiles start turned wrong: the first levels teach the game.
func _scramble_for_level(lv: int) -> int:
	match lv:
		1:
			return 2
		2:
			return 4
		3:
			return 7
	return -1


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


func _taps_needed(i: int) -> int:
	for k in 4:
		if _rotmask(base_mask[i], (rot[i] + k) % 4) == base_mask[i]:
			return k
	return 0


func _min_moves() -> int:
	var n := 0
	for i in GW * GH:
		n += _taps_needed(i)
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
	var sz := Vector2i(4, 7) if daily else _size_for_level(level)
	GW = sz.x
	GH = sz.y
	base_mask = _generate_tree()
	var leaves: Array[int] = []
	for i in GW * GH:
		if _degree(base_mask[i]) == 1:
			leaves.append(i)
	source = leaves[rng.randi_range(0, leaves.size() - 1)]
	rot.resize(GW * GH)
	var wrong := -1 if daily else _scramble_for_level(level)
	while true:
		if wrong < 0:
			for i in GW * GH:
				rot[i] = rng.randi_range(0, 3)
		else:
			rot.fill(0)
			var cand: Array[int] = []
			for i in GW * GH:
				if i != source and base_mask[i] != 15:
					cand.append(i)
			cand.shuffle()
			for k in mini(wrong, cand.size()):
				var i := cand[k]
				var r := rng.randi_range(1, 3)
				if _rotmask(base_mask[i], r) == base_mask[i]:
					r = 1
				rot[i] = r
		rot[source] = 0
		if not _is_solved():
			break


# ---------- screens ----------

## Fades to dark, runs cb, then fades back.
func _fade_to(cb: Callable) -> void:
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.18)
	tw.tween_callback(cb)
	tw.tween_property(fade, "color:a", 0.0, 0.28)
	tw.tween_callback(func(): fade.mouse_filter = Control.MOUSE_FILTER_IGNORE)


func _start_game(is_daily: bool) -> void:
	daily = is_daily
	if daily:
		rng.seed = hash("tiny-roads-" + _today())
	else:
		rng.randomize()
	mode = "game"
	menu.visible = false
	island_ui.visible = false
	hud.visible = true
	home.visible = false
	board.visible = true
	rig.rotation.y = 0.0
	zoom = 1.0
	_new_level()


func _show_menu() -> void:
	mode = "menu"
	menu.visible = true
	hud.visible = false
	island_ui.visible = false
	pointer.visible = false
	tutorial_label.visible = false
	board.visible = false
	home.visible = true
	_frame(HOME_W, HOME_H)
	zoom = 1.9
	_retext()


func _show_island() -> void:
	mode = "island"
	menu.visible = false
	hud.visible = false
	island_ui.visible = true
	board.visible = false
	home.visible = true
	rig.rotation.y = 0.0
	_frame(HOME_W, HOME_H)
	zoom = 1.25
	_retext()


# ---------- level building ----------

func _new_level() -> void:
	for c in board.get_children():
		c.queue_free()
	pivots.clear()
	tile_meshes.clear()
	spin_tweens.clear()
	vis_angle.clear()
	houses.clear()
	_setup_puzzle()
	_best_moves = _min_moves()
	_building = true
	for i in GW * GH:
		_build_tile(i)
	var frame := _box(Vector3(GW * TILE + 0.3, 0.5, GH * TILE + 0.3), mat_white, Vector3(0, -0.4, 0), board)
	frame.name = "Frame"
	_frame(GW, GH)
	moves = 0
	solved = false
	win_panel.visible = false
	var tut := not daily and level <= 2
	tutorial_label.visible = tut
	_retext()
	_refresh()
	_building = false


func _frame(w: int, h: int) -> void:
	view_w = w
	view_h = h
	var iw := w * TILE
	var ih := h * TILE
	(island_sand.mesh as BoxMesh).size = Vector3(iw + 1.2, 0.5, ih + 1.2)
	(island_earth.mesh as BoxMesh).size = Vector3(iw + 0.4, 2.0, ih + 0.4)
	water.set_shader_parameter("island_half", Vector2(iw / 2.0 + 0.6, ih / 2.0 + 0.6))
	_fit_camera()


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


func _grass(parent: Node3D) -> void:
	var g := _model("grass", parent)
	g.scale = Vector3(TILE * 0.96, TILE, TILE * 0.96)


func _road(parent: Node3D, m: int) -> void:
	var half := TILE / 2.0
	var hw := ROAD_W / 2.0
	var arm_len := half - hw
	var arm_mid := hw + arm_len / 2.0
	_box(Vector3(ROAD_W, 0.04, ROAD_W), mat_asphalt, Vector3(0, ROAD_Y, 0), parent)
	for d in 4:
		var dv: Vector2i = DIRS[d]
		var along := Vector3(dv.x, 0, dv.y)
		var side := Vector3(-dv.y, 0, dv.x)
		var is_x := dv.x != 0
		if m & (1 << d):
			var sz := Vector3(arm_len, 0.04, ROAD_W) if is_x else Vector3(ROAD_W, 0.04, arm_len)
			_box(sz, mat_asphalt, along * arm_mid + Vector3(0, ROAD_Y, 0), parent)
			var curb := Vector3(arm_len, 0.07, 0.07) if is_x else Vector3(0.07, 0.07, arm_len)
			_box(curb, mat_curb, along * arm_mid + side * (hw + 0.035) + Vector3(0, ROAD_Y + 0.02, 0), parent)
			_box(curb, mat_curb, along * arm_mid - side * (hw + 0.035) + Vector3(0, ROAD_Y + 0.02, 0), parent)
			var dash := Vector3(0.28, 0.045, 0.06) if is_x else Vector3(0.06, 0.045, 0.28)
			_box(dash, mat_white, along * (hw + arm_len * 0.55) + Vector3(0, ROAD_Y + 0.005, 0), parent)
		else:
			var c2 := Vector3(0.07, 0.07, ROAD_W + 0.14) if is_x else Vector3(ROAD_W + 0.14, 0.07, 0.07)
			_box(c2, mat_curb, along * (hw + 0.035) + Vector3(0, ROAD_Y + 0.02, 0), parent)


func _build_tile(i: int) -> void:
	var pivot := Node3D.new()
	board.add_child(pivot)
	pivot.position = _cell_pos(i)
	var angle := -PI / 2.0 * rot[i]
	pivot.rotation.y = angle
	_block(pivot, mat_frame)
	_grass(pivot)
	var m := base_mask[i]
	_road(pivot, m)
	if i == source:
		_build_main_house(pivot, m)
	elif _degree(m) == 1:
		_build_house(pivot, m, i)
	pivots.append(pivot)
	var list: Array = []
	_collect_meshes(pivot, list)
	tile_meshes.append(list)
	vis_angle.append(angle)
	spin_tweens.append(null)


func _exit_dir(m: int) -> int:
	for k in 4:
		if m & (1 << k):
			return k
	return 0


## Light walls and a coloured roof on a Kenney building. Returns its materials.
func _paint_building(node: Node3D, name: String, roof_color: Color, roof_mat: Material = null) -> Dictionary:
	var mats: Array = []
	var parts: Array = []
	_collect_meshes(node, parts)
	for mi in parts:
		var m3 := mi as MeshInstance3D
		var src := m3.mesh.surface_get_material(0) if m3.mesh and m3.mesh.get_surface_count() > 0 else null
		var tex: Texture2D = null
		if src is BaseMaterial3D:
			tex = (src as BaseMaterial3D).albedo_texture
		var sm := ShaderMaterial.new()
		sm.shader = house_shader
		sm.set_shader_parameter("tex", tex)
		m3.material_override = sm
		mats.append(sm)
	var h: float = HEIGHTS.get(name, 1.0) * node.scale.y
	var foot := node.scale.x
	var rm: Material = roof_mat
	if rm == null:
		rm = _mat(roof_color)
	var holder := node.get_parent() as Node3D
	var base := node.position
	var r1 := _box(Vector3(0.94 * foot, 0.12, 0.94 * foot), rm, base + Vector3(0, h + 0.05, 0), holder)
	var r2 := _box(Vector3(0.62 * foot, 0.1, 0.62 * foot), rm, base + Vector3(0, h + 0.15, 0), holder)
	return {"mats": mats, "roof": rm, "color": roof_color, "top": h, "parts": [r1, r2]}


## An ordinary house at a dead end, facing its road.
func _build_house(pivot: Node3D, m: int, i: int) -> void:
	var holder := Node3D.new()
	pivot.add_child(holder)
	holder.rotation.y = -PI / 2.0 * _exit_dir(m)
	var name: String = HOUSES[rng.randi_range(0, HOUSES.size() - 1)]
	var house := _model(name, holder, Vector3(0, 0.1, TILE * 0.17), PI, TILE * 0.72)
	house.scale.y = TILE * (0.62 if name == "building-small-a" or name == "building-small-d" else 0.42)
	var color: Color = ROOF_COLORS[houses.size() % ROOF_COLORS.size()]
	var rec := _paint_building(house, name, color)
	rec["node"] = holder
	rec["smoke"] = _add_smoke(holder, Vector3(0.3, rec["top"] + 0.3, TILE * 0.17))
	rec["on"] = true
	houses[i] = rec
	_set_house(rec, false, false)


## Grey and quiet until connected; then colour, a hop, a sound and smoke.
func _set_house(rec: Dictionary, on: bool, animate: bool) -> void:
	if rec["on"] == on:
		return
	rec["on"] = on
	var g := 0.0 if on else 1.0
	var roof_col: Color = rec["color"] if on else Color(0.36, 0.38, 0.41)
	if animate:
		var tw := create_tween().set_parallel(true)
		for sm in rec["mats"]:
			tw.tween_property(sm, "shader_parameter/grey", g, 0.3)
		tw.tween_property(rec["roof"], "albedo_color", roof_col, 0.3)
		if on:
			var n: Node3D = rec["node"]
			var hop := create_tween()
			hop.tween_property(n, "position:y", 0.45, 0.12).set_ease(Tween.EASE_OUT)
			hop.tween_property(n, "position:y", 0.0, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			snd_link.pitch_scale = rng.randf_range(1.0, 1.25)
			snd_link.play()
	else:
		for sm in rec["mats"]:
			(sm as ShaderMaterial).set_shader_parameter("grey", g)
		(rec["roof"] as StandardMaterial3D).albedo_color = roof_col
	(rec["smoke"] as CPUParticles3D).emitting = on


func _build_main_house(pivot: Node3D, m: int) -> void:
	var holder := Node3D.new()
	pivot.add_child(holder)
	holder.rotation.y = -PI / 2.0 * _exit_dir(m)
	var scl := TILE * 0.78
	var mh := _model("building-small-b", holder, Vector3(0, 0.1, TILE * 0.13), PI, scl)
	mh.scale.y = TILE * 0.5
	var rec := _paint_building(mh, "building-small-b", Color.WHITE, mat_gold)
	var roof: float = rec["top"] + 0.1
	var pole_pos := Vector3(0, roof + 0.1, TILE * 0.13)
	_box(Vector3(0.06, 1.1, 0.06), mat_white, pole_pos + Vector3(0, 0.55, 0), holder)
	flag = Node3D.new()
	holder.add_child(flag)
	flag.position = pole_pos + Vector3(0.03, 0.9, 0)
	_box(Vector3(0.72, 0.42, 0.04), mat_flag, Vector3(0.36, 0, 0), flag)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.84
	tm.outer_radius = 0.93
	tm.rings = 24
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = mat_gold
	ring.position = Vector3(0, 0.16, 0)
	ring.scale = Vector3(1, 0.3, 1)
	holder.add_child(ring)
	if not _building or true:
		_add_smoke(holder, Vector3(0.35, roof + 0.35, TILE * 0.13))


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
	for i in houses:
		_set_house(houses[i], lit.has(i), not _building)
	level_label.text = t("daily_short") if daily else t("level") % level
	moves_label.text = t("moves") % moves
	coins_label.text = t("coins") % coins
	hint_button.text = t("hint") % hints if hints > 0 else t("hint_buy") % HINT_PRICE
	_update_pointer()
	if not solved and _is_solved():
		_on_win()


func _update_pointer() -> void:
	pointer_tile = -1
	if mode == "game" and not daily and level <= 2 and not solved:
		for i in GW * GH:
			if i != source and _taps_needed(i) > 0:
				pointer_tile = i
				break
	pointer.visible = pointer_tile >= 0


# ---------- camera ----------

func _fit_camera() -> void:
	if camera == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var aspect := vp.y / maxf(vp.x, 1.0)
	var tan_h := tan(deg_to_rad(camera.fov) / 2.0)
	var tan_v := tan_h * aspect
	var pitch := deg_to_rad(CAM_PITCH)
	var need_w := view_w * TILE + 1.0
	var need_h := view_h * TILE * sin(pitch) + 1.0
	var d_w := need_w / (2.0 * tan_h)
	var d_h := need_h / (2.0 * tan_v * 0.72)
	cam_distance = maxf(d_w, d_h)
	_place_camera()


func _place_camera() -> void:
	var pitch := deg_to_rad(CAM_PITCH)
	var d := cam_distance * zoom
	var target := Vector3(0, 0, 0.02 * d)
	camera.position = target + Vector3(0, sin(pitch), cos(pitch)) * d
	camera.look_at(target, Vector3.UP)


# ---------- input ----------

func _unhandled_input(event: InputEvent) -> void:
	if solved or mode != "game":
		return
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var from := camera.project_ray_origin(mb.position)
	var dir := camera.project_ray_normal(mb.position)
	if absf(dir.y) < 0.0001:
		return
	var hit := from + dir * ((0.1 - from.y) / dir.y)
	var x := floori(hit.x / TILE + GW / 2.0)
	var y := floori(hit.z / TILE + GH / 2.0)
	if x < 0 or y < 0 or x >= GW or y >= GH:
		return
	_rotate_tile(y * GW + x, true)


func _rotate_tile(i: int, counts: bool) -> void:
	if i == source:
		var w := create_tween()
		var base_angle := vis_angle[i]
		w.tween_property(pivots[i], "rotation:y", base_angle + 0.12, 0.06)
		w.tween_property(pivots[i], "rotation:y", base_angle - 0.12, 0.1)
		w.tween_property(pivots[i], "rotation:y", base_angle, 0.06)
		_buzz(10)
		return
	rot[i] = (rot[i] + 1) % 4
	if counts:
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
	_buzz(18)
	_refresh()


func _on_hint() -> void:
	if solved or mode != "game":
		return
	if hints <= 0:
		if coins < HINT_PRICE:
			_flash(coins_label)
			return
		coins -= HINT_PRICE
		hints += 1
	var target := -1
	for i in GW * GH:
		if i != source and _taps_needed(i) > 0:
			target = i
			break
	if target < 0:
		return
	hints -= 1
	_save()
	var k := _taps_needed(target)
	for _j in k:
		_rotate_tile(target, false)


func _flash(c: Control) -> void:
	var tw := create_tween()
	tw.tween_property(c, "modulate", Color(1, 0.4, 0.4), 0.1)
	tw.tween_property(c, "modulate", Color.WHITE, 0.3)


func _stars_for(m: int, best: int) -> int:
	if m <= best + 2:
		return 3
	if m <= int(best * 1.6) + 4:
		return 2
	return 1


func _on_win() -> void:
	solved = true
	pointer.visible = false
	tutorial_label.visible = false
	_buzz(60)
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
	for k in mini(targets.size(), 3):
		var path: Array[int] = []
		var c: int = targets[k]
		while c != -1:
			path.push_front(c)
			c = parent[c]
		_drive_truck(path, TRUCKS[k % TRUCKS.size()], start_delay + k * 0.6)

	var stars := _stars_for(moves, _best_moves)
	var reward := 10 + stars * 5
	var extra := ""
	if daily:
		if daily_done != _today():
			daily_streak = daily_streak + 1 if daily_done == _yesterday() else 1
			daily_done = _today()
			reward = 30 + mini(daily_streak, 7) * 5
			hints += 1
			extra = "\n" + t("streak") % daily_streak
		else:
			reward = 0
		win_title.text = t("win_daily")
		next_button.text = t("menu")
	else:
		level += 1
		win_title.text = t("win")
		next_button.text = t("next")
	coins += reward
	_save()
	for c in win_stars.get_children():
		c.queue_free()
	for s in 3:
		win_stars.add_child(StarIcon.new(s < stars))
	win_info.text = (t("win_info") % [moves, reward]) + extra
	coins_label.text = t("coins") % coins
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
	var truck := _model(model, holder, Vector3.ZERO, 0.0, 0.3)
	truck.rotation.y = PI
	var p0 := _cell_pos(path[0]) + Vector3(0, ROAD_Y, 0)
	var p1 := _cell_pos(path[1]) + Vector3(0, ROAD_Y, 0)
	holder.position = p0
	holder.rotation.y = atan2(-(p1.x - p0.x), -(p1.z - p0.z))
	holder.visible = false
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func(): holder.visible = true)
	for k in range(1, path.size()):
		var target := _cell_pos(path[k]) + Vector3(0, ROAD_Y, 0)
		var prev := _cell_pos(path[k - 1]) + Vector3(0, ROAD_Y, 0)
		var yaw := atan2(-(target.x - prev.x), -(target.z - prev.z))
		tw.tween_property(holder, "rotation:y", yaw, 0.12)
		tw.tween_property(holder, "position", target, 0.45)


func _click() -> void:
	snd_rotate.pitch_scale = 1.3
	snd_rotate.play()
	_buzz(12)


func _on_next() -> void:
	_click()
	if daily:
		_fade_to(_show_menu)
	else:
		_fade_to(_new_level)


func _on_restart() -> void:
	_click()
	if solved:
		return
	if daily:
		rng.seed = hash("tiny-roads-" + _today())
	_fade_to(_new_level)


func _on_play() -> void:
	_click()
	_fade_to(func(): _start_game(false))


func _on_daily() -> void:
	_click()
	_fade_to(func(): _start_game(true))


func _on_menu() -> void:
	_click()
	_fade_to(_show_menu)


func _on_island() -> void:
	_click()
	_fade_to(_show_island)


func _on_sound() -> void:
	sound_on = not sound_on
	_apply_sound()
	_save()
	_click()


func _on_vibro() -> void:
	vibro_on = not vibro_on
	_save()
	_click()
	_retext()


func _on_lang() -> void:
	lang = (lang + 1) % LANGS.size()
	_save()
	_click()
	_retext()


func _apply_sound() -> void:
	AudioServer.set_bus_mute(0, not sound_on)
	_retext()


## Puts every text on screen in the chosen language.
func _retext() -> void:
	if play_button == null:
		return
	subtitle_label.text = t("subtitle")
	play_button.text = t("play") % level
	daily_button.text = (t("daily_done") if daily_done == _today() else t("daily")) % daily_streak
	island_button.text = t("my_island")
	menu_coins.text = t("coins_menu") % coins
	_toggle_style(sound_button, t("sound"), sound_on)
	_toggle_style(vibro_button, t("vibro"), vibro_on)
	lang_button.text = LANGS[lang]
	menu_button.text = t("menu")
	restart_button.text = t("restart")
	tutorial_label.text = t("tutorial")
	island_title.text = t("my_island")
	back_button.text = t("back")
	if level_label:
		level_label.text = t("daily_short") if daily else t("level") % level
		moves_label.text = t("moves") % moves
		coins_label.text = t("coins") % coins
		hint_button.text = t("hint") % hints if hints > 0 else t("hint_buy") % HINT_PRICE
	_update_island_ui()


func _toggle_style(b: Button, text: String, on: bool) -> void:
	b.text = text
	var bg := Color(1, 1, 1, 0.92) if on else Color(0.55, 0.6, 0.66, 0.85)
	b.add_theme_stylebox_override("normal", _panel_style(bg, 32))
	b.add_theme_stylebox_override("hover", _panel_style(bg.lightened(0.08), 32))
	b.add_theme_stylebox_override("pressed", _panel_style(bg.darkened(0.12), 32))
	var fg := Color(0.16, 0.3, 0.45) if on else Color(0.95, 0.95, 0.97)
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(st, fg)


# ---------- player's own island ----------

func _home_price(i: int) -> int:
	return 20 + i * 15


func _home_pos(i: int) -> Vector3:
	var x := i % HOME_W
	var y := i / HOME_W
	return Vector3((x - (HOME_W - 1) / 2.0) * TILE, 0, (y - (HOME_H - 1) / 2.0) * TILE)


func _build_home() -> void:
	for c in home.get_children():
		c.queue_free()
	for i in HOME_W * HOME_H:
		var plot := Node3D.new()
		home.add_child(plot)
		plot.position = _home_pos(i)
		_block(plot, mat_earth)
		_grass(plot)
		if i < home_built:
			_home_item(plot, i, false)


func _home_item(plot: Node3D, i: int, animate: bool) -> void:
	var name: String = HOME_ITEMS[i]
	var is_house := name.begins_with("building")
	var holder := Node3D.new()
	plot.add_child(holder)
	var scl := TILE * (0.72 if is_house else 0.96)
	var item := _model(name, holder, Vector3(0, 0.1, 0), PI / 2.0 * (i % 4), scl)
	if is_house:
		item.scale.y = TILE * 0.5
		var rec := _paint_building(item, name, ROOF_COLORS[i % ROOF_COLORS.size()])
		_add_smoke(holder, Vector3(0.3, rec["top"] + 0.35, 0))
	if animate:
		holder.scale = Vector3.ONE * 0.01
		create_tween().tween_property(holder, "scale", Vector3.ONE, 0.45) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _update_island_ui() -> void:
	if home_info == null:
		return
	if home_built >= HOME_ITEMS.size():
		home_info.text = t("complete")
		build_button.visible = false
		return
	build_button.visible = true
	home_info.text = t("built") % [home_built, HOME_ITEMS.size(), coins]
	build_button.text = t("build") % _home_price(home_built)


func _on_build() -> void:
	if home_built >= HOME_ITEMS.size():
		return
	var price := _home_price(home_built)
	if coins < price:
		_flash(home_info)
		home_info.text = t("need") % price
		return
	coins -= price
	var plot: Node3D = home.get_child(home_built)
	_home_item(plot, home_built, true)
	home_built += 1
	_save()
	snd_win.play()
	_buzz(40)
	_update_island_ui()


# ---------- icon ----------

## Renders the game icon (the main house tile) to PNG files, then quits.
func _render_icon() -> void:
	get_viewport().transparent_bg = true
	env.background_mode = Environment.BG_CLEAR_COLOR
	island_sand.visible = false
	island_earth.visible = false
	for c in get_children():
		if c is MeshInstance3D and c.material_override == water:
			c.visible = false
	GW = 1
	GH = 1
	board = Node3D.new()
	add_child(board)
	var pivot := Node3D.new()
	board.add_child(pivot)
	_box(Vector3(TILE, 0.6, TILE), mat_earth, Vector3(0, -0.31, 0), pivot)
	_grass(pivot)
	_road(pivot, 4)
	_build_main_house(pivot, 4)
	pivot.rotation.y = deg_to_rad(-35)
	camera = Camera3D.new()
	camera.fov = 30
	add_child(camera)
	camera.make_current()
	camera.position = Vector3(0, 6.6, 8.3)
	camera.look_at(Vector3(0, 0.95, 0), Vector3.UP)
	var parts: Array = []
	_find_particles(board, parts)
	for p in parts:
		(p as Node3D).visible = false
	for _i in 8:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://build_icon_fg.png")
	get_tree().quit()


func _find_particles(n: Node, out: Array) -> void:
	if n is CPUParticles3D:
		out.append(n)
	for c in n.get_children():
		_find_particles(c, out)


# ---------- assets and materials ----------

func _load_assets() -> void:
	var city := ["grass", "grass-trees", "grass-trees-tall", "pavement", "pavement-fountain", "building-garage"]
	city.append_array(HOUSES)
	for n in city:
		models[n] = load("res://assets/city/%s.glb" % n)
	for n in TRUCKS:
		models[n] = load("res://assets/vehicles/%s.glb" % n)
	var lilita: FontFile = load("res://assets/fonts/lilita_one_regular.ttf")
	var nunito: FontFile = load("res://assets/fonts/Nunito.ttf")
	var heavy := FontVariation.new()
	heavy.base_font = nunito
	heavy.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 900}
	lilita.fallbacks = [heavy]
	font = lilita
	house_shader = load("res://house.gdshader")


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
	mat_asphalt = _mat(Color(0.27, 0.28, 0.31))
	mat_curb = _mat(Color(0.86, 0.86, 0.84))
	mat_gold = _mat(Color(0.95, 0.62, 0.02), 0.45)
	mat_gold.metallic = 0.3
	mat_gold.emission_enabled = true
	mat_gold.emission = Color(0.9, 0.55, 0.05)
	mat_gold.emission_energy_multiplier = 0.25
	mat_smoke = _mat(Color(0.92, 0.92, 0.95))
	mat_smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_smoke.vertex_color_use_as_albedo = true
	mat_glow = StandardMaterial3D.new()
	mat_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat_glow.albedo_color = Color(1.0, 0.85, 0.4, 0.1)


func _box(size: Vector3, mat: Material, pos: Vector3, parent: Node) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


# ---------- world ----------

func _make_world() -> void:
	var env_node := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.33, 0.45)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.85, 1.0)
	env.ambient_light_energy = 0.34
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.08
	env_node.environment = env
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -35, 0)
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
	home = Node3D.new()
	add_child(home)

	music = AudioStreamPlayer.new()
	var ms: AudioStream = load("res://assets/sounds/music.ogg")
	if ms is AudioStreamOggVorbis:
		(ms as AudioStreamOggVorbis).loop = true
	music.stream = ms
	music.volume_db = -9.0
	music.autoplay = true
	add_child(music)
	snd_rotate = AudioStreamPlayer.new()
	snd_rotate.stream = load("res://assets/sounds/rotate.ogg")
	add_child(snd_rotate)
	snd_win = AudioStreamPlayer.new()
	snd_win.stream = load("res://assets/sounds/placement-c.ogg")
	add_child(snd_win)
	snd_link = AudioStreamPlayer.new()
	snd_link.stream = load("res://assets/sounds/placement-a.ogg")
	snd_link.volume_db = -3.0
	add_child(snd_link)


func _add_smoke(parent: Node3D, local_pos: Vector3) -> CPUParticles3D:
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
	curve.add_point(Vector2(0, 0.6))
	curve.add_point(Vector2(0.5, 1.4))
	curve.add_point(Vector2(1, 2.0))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.85))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = grad
	return p


func _make_life() -> void:
	for k in 2:
		var g := Node3D.new()
		add_child(g)
		_box(Vector3(0.12, 0.08, 0.34), mat_white, Vector3.ZERO, g)
		var wl := Node3D.new()
		g.add_child(wl)
		_box(Vector3(0.5, 0.02, 0.16), mat_white, Vector3(-0.25, 0, 0), wl)
		var wr := Node3D.new()
		g.add_child(wr)
		_box(Vector3(0.5, 0.02, 0.16), mat_white, Vector3(0.25, 0, 0), wr)
		gulls.append({"node": g, "wl": wl, "wr": wr, "r": rng.randf_range(10.0, 12.0),
			"h": rng.randf_range(2.5, 3.2), "a": rng.randf() * TAU, "speed": rng.randf_range(0.2, 0.3)})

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
	if rig == null or pointer == null:
		return
	var tm := Time.get_ticks_msec() / 1000.0
	if mode == "menu":
		rig.rotation.y += delta * 0.12
	if is_instance_valid(flag):
		flag.rotation.y = sin(tm * 3.0) * 0.35
	if pointer.visible and pointer_tile >= 0 and pointer_tile < pivots.size():
		pointer.position = camera.unproject_position(pivots[pointer_tile].global_position + Vector3(0, 0.2, 0))
		var s := 1.0 + sin(tm * 5.0) * 0.12
		pointer.scale = Vector2(s, s)
	for g in gulls:
		g["a"] += g["speed"] * delta
		var n: Node3D = g["node"]
		var a: float = g["a"]
		var r: float = g["r"]
		n.position = Vector3(cos(a) * r, g["h"] + sin(tm * 0.8 + r) * 0.3, sin(a) * r)
		n.rotation.y = -a
		var flap := sin(tm * 7.0 + r) * 0.5
		(g["wl"] as Node3D).rotation.z = flap
		(g["wr"] as Node3D).rotation.z = -flap
	for b in boats:
		b["a"] += b["speed"] * delta
		var n: Node3D = b["node"]
		var a: float = b["a"]
		var r: float = b["r"]
		var p := Vector3(cos(a) * r, -0.72, sin(a) * r)
		p.y += sin(p.x * 0.55 + tm * 1.1) * 0.07 + sin(p.z * 0.75 - tm * 0.85) * 0.06
		n.position = p
		n.rotation.y = -a
		n.rotation.z = sin(tm * 1.3 + r) * 0.06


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
	s.content_margin_left = 20
	s.content_margin_right = 20
	s.content_margin_top = 12
	s.content_margin_bottom = 12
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


func _outlined(text: String, size: int) -> Label:
	var l := _label(text, size, Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.3, 0.48))
	l.add_theme_constant_override("outline_size", maxi(8, size / 5))
	return l


func _button(text: String, bg: Color, size: int, min_size: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.clip_text = true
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


func _chip(text: String) -> Array:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _panel_style(Color(1, 1, 1, 0.92)))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := _label(text, 34, Color(0.16, 0.3, 0.45))
	p.add_child(l)
	return [p, l]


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

	pointer = RingMark.new()
	pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pointer.visible = false
	hud.add_child(pointer)

	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 20
	top.offset_right = -20
	top.offset_top = 56
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 10)
	hud.add_child(top)
	var a := _chip("")
	level_label = a[1]
	top.add_child(a[0])
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(gap)
	var b := _chip("")
	coins_label = b[1]
	coins_label.add_theme_color_override("font_color", Color(0.85, 0.55, 0.05))
	top.add_child(b[0])
	var c := _chip("")
	moves_label = c[1]
	top.add_child(c[0])

	tutorial_label = _outlined("", 32)
	tutorial_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	tutorial_label.offset_top = 124
	tutorial_label.offset_left = 20
	tutorial_label.offset_right = -20
	tutorial_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tutorial_label.visible = false
	hud.add_child(tutorial_label)

	var bottom := HBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 20
	bottom.offset_right = -20
	bottom.offset_top = -150
	bottom.offset_bottom = -50
	bottom.add_theme_constant_override("separation", 14)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(bottom)
	menu_button = _button("", Color(1, 1, 1, 0.92), 34, Vector2(0, 96), _on_menu)
	menu_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(menu_button)
	hint_button = _button("", Color(1.0, 0.72, 0.2), 34, Vector2(0, 96), _on_hint)
	hint_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_button.size_flags_stretch_ratio = 1.5
	bottom.add_child(hint_button)
	restart_button = _button("", Color(1, 1, 1, 0.92), 34, Vector2(0, 96), _on_restart)
	restart_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(restart_button)

	var center := CenterContainer.new()
	_full(center)
	hud.add_child(center)
	win_panel = PanelContainer.new()
	var ws := _panel_style(Color(1, 1, 1, 0.97), 40)
	ws.content_margin_left = 44
	ws.content_margin_right = 44
	ws.content_margin_top = 34
	ws.content_margin_bottom = 34
	win_panel.add_theme_stylebox_override("panel", ws)
	center.add_child(win_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	win_panel.add_child(vb)
	win_title = _label("", 54, Color(0.95, 0.55, 0.2))
	vb.add_child(win_title)
	win_stars = HBoxContainer.new()
	win_stars.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(win_stars)
	win_info = _label("", 34, Color(0.3, 0.38, 0.45))
	vb.add_child(win_info)
	next_button = _button("", Color(0.36, 0.75, 0.35), 46, Vector2(420, 110), _on_next)
	vb.add_child(next_button)
	win_panel.visible = false

	# --- main menu ---
	menu = Control.new()
	_full(menu)
	root.add_child(menu)
	var mv := VBoxContainer.new()
	mv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mv.offset_left = 50
	mv.offset_right = -50
	mv.offset_top = 150
	mv.offset_bottom = -90
	mv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mv.add_theme_constant_override("separation", 22)
	menu.add_child(mv)
	mv.add_child(_outlined("Tiny Roads", 130))
	subtitle_label = _outlined("", 44)
	mv.add_child(subtitle_label)
	menu_coins = _outlined("", 40)
	menu_coins.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	mv.add_child(menu_coins)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mv.add_child(spacer)
	play_button = _button("", Color(0.36, 0.75, 0.35), 54, Vector2(0, 136), _on_play)
	mv.add_child(play_button)
	daily_button = _button("", Color(1.0, 0.72, 0.2), 36, Vector2(0, 100), _on_daily)
	mv.add_child(daily_button)
	island_button = _button("", Color(0.35, 0.62, 0.9), 40, Vector2(0, 100), _on_island)
	mv.add_child(island_button)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	mv.add_child(row)
	sound_button = _button("", Color(1, 1, 1, 0.92), 32, Vector2(0, 90), _on_sound)
	sound_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sound_button)
	vibro_button = _button("", Color(1, 1, 1, 0.92), 32, Vector2(0, 90), _on_vibro)
	vibro_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(vibro_button)
	lang_button = _button("", Color(0.35, 0.62, 0.9), 34, Vector2(130, 90), _on_lang)
	row.add_child(lang_button)

	# --- my island ---
	island_ui = Control.new()
	_full(island_ui)
	root.add_child(island_ui)
	island_title = _outlined("", 80)
	island_title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	island_title.offset_top = 70
	island_ui.add_child(island_title)
	var iv := VBoxContainer.new()
	iv.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	iv.offset_left = 40
	iv.offset_right = -40
	iv.offset_top = -400
	iv.offset_bottom = -50
	iv.add_theme_constant_override("separation", 18)
	iv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	island_ui.add_child(iv)
	home_info = _outlined("", 36)
	home_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	iv.add_child(home_info)
	build_button = _button("", Color(0.36, 0.75, 0.35), 44, Vector2(0, 120), _on_build)
	iv.add_child(build_button)
	back_button = _button("", Color(1, 1, 1, 0.92), 40, Vector2(0, 96), _on_menu)
	iv.add_child(back_button)
	island_ui.visible = false

	# --- fade overlay for screen changes ---
	fade = ColorRect.new()
	_full(fade)
	fade.color = Color(SEA_DARK, 0.0)
	root.add_child(fade)
	_apply_sound()


# ---------- headless check ----------

func _selftest() -> void:
	var ok := true
	for lv in [1, 2, 3, 5, 10]:
		level = lv
		for k in 200:
			_setup_puzzle()
			if _min_moves() <= 0:
				ok = false
				print("FAIL: nothing to do on level ", lv)
				break
			var saved := rot.duplicate()
			for i in GW * GH:
				rot[i] = 0
			if not _is_solved():
				ok = false
				print("FAIL: answer not solved")
				break
			rot.assign(saved)
			for i in GW * GH:
				rot[i] = (rot[i] + _taps_needed(i)) % 4
			if not _is_solved():
				ok = false
				print("FAIL: taps_needed does not solve")
				break
	daily = true
	_setup_puzzle()
	if GW != 4 or GH != 7:
		ok = false
		print("FAIL: daily size")
	for key in TEXT:
		if (TEXT[key] as Array).size() != LANGS.size():
			ok = false
			print("FAIL: missing translation ", key)
	print("SELFTEST ", "OK" if ok else "FAILED")

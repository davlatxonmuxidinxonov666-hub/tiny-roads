extends Node3D
## Tiny Roads — tap a tile to rotate it. Connect every house to the main house.

const TILE := 2.0
# Directions: 0 = north (-z), 1 = east (+x), 2 = south (+z), 3 = west (-x)
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const ROOF_COLORS := [Color(0.27, 0.52, 0.88), Color(0.93, 0.36, 0.32), Color(0.62, 0.42, 0.84), Color(0.98, 0.55, 0.2)]
const WALL_COLORS := [Color(1.0, 0.95, 0.85), Color(0.98, 0.9, 0.78), Color(0.95, 0.94, 0.92), Color(1.0, 0.92, 0.88)]
const GRASS_A := Color(0.53, 0.78, 0.33)
const GRASS_B := Color(0.49, 0.74, 0.31)
const FLOWERS := [Color(1, 1, 1), Color(1.0, 0.85, 0.3), Color(1.0, 0.55, 0.65)]
const TRUCKS := ["vehicle-truck-red", "vehicle-truck-yellow", "vehicle-truck-green", "vehicle-truck-purple"]
const CAM_PITCH := 68.0
const SAVE_PATH := "user://save.cfg"
const TOP := 0.1            # height of the tile surface
const TRACE_PATH := "user://trace.log"
const HINT_PRICE := 30
const HOME_W := 4
const HOME_H := 4
const HOME_GIFT := 4        # the first row is there from the start
const HOME_ITEMS := ["trees", "main", "house", "pines",
	"trees", "house", "pines", "fountain", "house", "garden", "house", "trees",
	"pines", "house", "garden", "fountain"]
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
	"crash": ["Last time the game closed unexpectedly", "В прошлый раз игра закрылась сама", "O'tgan safar o'yin o'zi yopilib qoldi"],
	"crash_note": ["Please send this text to the developer:", "Отправь этот текст разработчику:", "Bu matnni dasturchiga yuboring:"],
	"copy": ["Copy", "Скопировать", "Nusxa olish"],
	"copied": ["Copied", "Скопировано", "Nusxa olindi"],
	"close": ["Close", "Закрыть", "Yopish"],
	"back": ["Back", "Назад", "Orqaga"],
}
const LANGS := ["EN", "RU", "UZ"]

var GW := 3
var GH := 6
var base_mask: Array[int] = []
var rot: Array[int] = []
var vis_angle: Array[float] = []
var pivots: Array[Node3D] = []
var tile_mats: Array[ShaderMaterial] = []
var tile_lit: Array[bool] = []
var lit_tweens: Array = []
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
var house_shader: Shader
var tile_shader: Shader
var house_meshes := {}      # house look -> ready mesh, shared by all levels
var win_tween: Tween
var trace: FileAccess
var trace_timer := 0.0
var rig: Node3D
var camera: Camera3D
var cam_distance := 12.0
var view_w := 3
var view_h := 6
var board: Node3D
var home: Node3D
var home_plots: Array[Node3D] = []
var sun: DirectionalLight3D
var island_sand: MeshInstance3D
var island_earth: MeshInstance3D
var island_grass: MeshInstance3D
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
var mat_sand: StandardMaterial3D
var mat_grass: StandardMaterial3D
var mat_paint: ShaderMaterial
var mat_white: StandardMaterial3D
var mat_smoke: StandardMaterial3D
var mat_flag: StandardMaterial3D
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
	Engine.max_fps = 60
	var crash := _open_trace()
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
	if crash != "":
		_show_crash(crash)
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


# ---------- crash journal ----------

## Every important step is written to a file at once. If the game dies, the next
## start finds a journal without a proper ending and returns its last lines.
func _open_trace() -> String:
	var crash := ""
	if FileAccess.file_exists(TRACE_PATH):
		var lines := FileAccess.get_file_as_string(TRACE_PATH).strip_edges().split("\n")
		var last := lines[lines.size() - 1]
		if lines.size() > 1 and not last.ends_with("PAUSED") and not last.ends_with("CLOSED"):
			crash = lines[0] + "\n" + "\n".join(lines.slice(maxi(1, lines.size() - 12)))
	trace = FileAccess.open(TRACE_PATH, FileAccess.WRITE)
	_log("v%s | %s | Android %s | %s" % [ProjectSettings.get_setting("application/config/version", "?"),
		OS.get_model_name(), OS.get_version(), RenderingServer.get_video_adapter_name()])
	return crash


func _log(what: String) -> void:
	if trace == null:
		return
	trace.store_line("%.1f %s" % [Time.get_ticks_msec() / 1000.0, what])
	trace.flush()


func _log_load() -> void:
	_log("%s lv%d fps%d draws%d mem%d gpu%d" % [mode, level, Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			_log("PAUSED")
		NOTIFICATION_APPLICATION_RESUMED:
			_log("resumed")
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST, NOTIFICATION_EXIT_TREE:
			_log("CLOSED")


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
	_stop_win()
	menu.visible = false
	island_ui.visible = false
	hud.visible = true
	home.visible = false
	board.visible = true
	rig.rotation.y = 0.0
	_new_level()


## The win panel must not pop up after the player has already left the level.
func _stop_win() -> void:
	if win_tween and win_tween.is_valid():
		win_tween.kill()
	win_panel.visible = false


func _show_menu() -> void:
	mode = "menu"
	_log("menu")
	_stop_win()
	menu.visible = true
	hud.visible = false
	island_ui.visible = false
	pointer.visible = false
	tutorial_label.visible = false
	board.visible = false
	home.visible = true
	_frame(HOME_W, HOME_H)
	_retext()


func _show_island() -> void:
	mode = "island"
	_log("island")
	menu.visible = false
	hud.visible = false
	island_ui.visible = true
	board.visible = false
	home.visible = true
	rig.rotation.y = 0.0
	_frame(HOME_W, HOME_H)
	_retext()


# ---------- level building ----------

func _new_level() -> void:
	_stop_win()
	for c in board.get_children():
		c.queue_free()
	pivots.clear()
	tile_mats.clear()
	tile_lit.clear()
	lit_tweens.clear()
	spin_tweens.clear()
	vis_angle.clear()
	houses.clear()
	_setup_puzzle()
	_log("build level %d daily=%s %dx%d" % [level, daily, GW, GH])
	_best_moves = _min_moves()
	_building = true
	for i in GW * GH:
		_build_tile(i)
	_frame(GW, GH)
	moves = 0
	solved = false
	var tut := not daily and level <= 2
	tutorial_label.visible = tut
	_retext()
	_refresh()
	_building = false
	_log("level ready")


func _frame(w: int, h: int) -> void:
	view_w = w
	view_h = h
	var iw := w * TILE
	var ih := h * TILE
	island_grass.mesh = _slab(iw + 0.4, ih + 0.4, 0.3, 0.2)
	island_earth.mesh = _slab(iw + 0.4, ih + 0.4, 0.3, 0.7)
	island_sand.mesh = _slab(iw + 1.9, ih + 1.9, 1.1, 0.8)
	water.set_shader_parameter("island_half", Vector2(iw / 2.0 + 0.95, ih / 2.0 + 0.95))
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


# ---------- low-poly pieces, baked into one mesh ----------

## A piece of a baked mesh: any primitive, where it stands, and its colour.
func _piece(list: Array, mesh: PrimitiveMesh, pos: Vector3, color: Color, turn := Basis.IDENTITY) -> void:
	list.append([mesh, Transform3D(turn, pos), color])


func _cube(list: Array, size: Vector3, pos: Vector3, color: Color, turn := Basis.IDENTITY) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	_piece(list, bm, pos, color, turn)


func _ball(list: Array, r: float, pos: Vector3, color: Color, squash := 1.0) -> void:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0 * squash
	sm.radial_segments = 10
	sm.rings = 5
	_piece(list, sm, pos, color)


func _tube(list: Array, bottom: float, top: float, h: float, pos: Vector3, color: Color, sides := 10) -> void:
	var cm := CylinderMesh.new()
	cm.bottom_radius = bottom
	cm.top_radius = top
	cm.height = h
	cm.radial_segments = sides
	cm.rings = 0
	_piece(list, cm, pos, color)


## Glues all pieces together: one mesh means one draw call on the phone.
func _bake(list: Array) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for it in list:
		var arr: Array = (it[0] as PrimitiveMesh).get_mesh_arrays()
		var xf: Transform3D = it[1]
		var c: Color = it[2]
		var from := verts.size()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for k in v.size():
			verts.append(xf * v[k])
			norms.append(xf.basis * n[k])
			cols.append(c)
		for k: int in arr[Mesh.ARRAY_INDEX]:
			idx.append(from + k)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	out[Mesh.ARRAY_COLOR] = cols
	out[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return am


func _show_mesh(mesh: Mesh, mat: Material, parent: Node3D, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Flat slab with rounded corners; its top is at y = 0.
func _slab(w: float, h: float, r: float, thick: float) -> ArrayMesh:
	var ring: Array[Vector2] = []
	for q in 4:
		var c := Vector2((w / 2.0 - r) * (1 if q == 0 or q == 3 else -1), (h / 2.0 - r) * (1 if q < 2 else -1))
		for k in 7:
			var a := (q + k / 6.0) * PI / 2.0
			ring.append(c + Vector2(cos(a), sin(a)) * r)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := ring.size()
	for k in n:
		var a := ring[k]
		var b := ring[(k + 1) % n]
		st.set_normal(Vector3.UP)
		for p in [Vector2.ZERO, a, b]:
			st.add_vertex(Vector3(p.x, 0, p.y))
		var e := (b - a).normalized()
		st.set_normal(Vector3(e.y, 0, -e.x))
		for p in [Vector3(a.x, 0, a.y), Vector3(a.x, -thick, a.y), Vector3(b.x, 0, b.y),
				Vector3(b.x, 0, b.y), Vector3(a.x, -thick, a.y), Vector3(b.x, -thick, b.y)]:
			st.add_vertex(p)
	return st.commit()


# ---------- tiles ----------

## Ground of one tile with its road. Returns the tile's own material.
func _ground(parent: Node3D, m: int, dark: bool, home_tile: bool, decor: bool) -> ShaderMaterial:
	var list := []
	_cube(list, Vector3(TILE, 0.3, TILE), Vector3(0, TOP - 0.15, 0), Color(0.44, 0.67, 0.28))
	var top := PlaneMesh.new()
	top.size = Vector2(TILE, TILE)
	_piece(list, top, Vector3(0, TOP + 0.002, 0), Color(1, 1, 1, 0))
	if decor:
		var k := rng.randi_range(0, 3)
		var at := Vector3(0.76 if k % 2 == 0 else -0.76, TOP, 0.76 if k < 2 else -0.76)
		if rng.randf() < 0.5:
			_ball(list, 0.15, at + Vector3(0, 0.05, 0), Color(0.33, 0.6, 0.27), 0.9)
			_ball(list, 0.1, at + Vector3(-signf(at.x) * 0.13, 0.03, 0.03), Color(0.4, 0.68, 0.3), 0.9)
		else:
			var fc: Color = FLOWERS[rng.randi_range(0, FLOWERS.size() - 1)]
			for off in [Vector3(0.08, 0, 0.06), Vector3(-0.09, 0, 0.02), Vector3(0.0, 0, -0.1)]:
				_ball(list, 0.045, at + off + Vector3(0, 0.05, 0), fc)
	var mat := ShaderMaterial.new()
	mat.shader = tile_shader
	mat.set_shader_parameter("arms", Vector4(m & 1, (m >> 1) & 1, (m >> 2) & 1, (m >> 3) & 1))
	mat.set_shader_parameter("grass", GRASS_B if dark else GRASS_A)
	mat.set_shader_parameter("plaza", 1.0 if home_tile else 0.0)
	mat.set_shader_parameter("lit", 0.0)
	_show_mesh(_bake(list), mat, parent, false)
	return mat


func _build_tile(i: int) -> void:
	var pivot := Node3D.new()
	board.add_child(pivot)
	pivot.position = _cell_pos(i)
	var angle := -PI / 2.0 * rot[i]
	pivot.rotation.y = angle
	var m := base_mask[i]
	var leaf := _degree(m) == 1
	tile_mats.append(_ground(pivot, m, (i % GW + i / GW) % 2 == 1, i == source, not leaf and rng.randf() < 0.55))
	tile_lit.append(false)
	lit_tweens.append(null)
	if i == source:
		_build_main_house(pivot, m)
	elif leaf:
		_build_house(pivot, m, i)
	pivots.append(pivot)
	vis_angle.append(angle)
	spin_tweens.append(null)


func _exit_dir(m: int) -> int:
	for k in 4:
		if m & (1 << k):
			return k
	return 0


## Two sloping roof halves, the ridge runs along z (or along x when turned).
func _gable(list: Array, w: float, d: float, y: float, rise: float, roof: Color, wall: Color, turned: bool, at := Vector3.ZERO) -> void:
	var t0 := Basis(Vector3.UP, PI / 2.0) if turned else Basis.IDENTITY
	var span := w / 2.0 + 0.1
	var slope := atan2(rise, span)
	var len := sqrt(span * span + rise * rise)
	var pm := PrismMesh.new()
	pm.size = Vector3(w, rise * w / 2.0 / span, d)
	_piece(list, pm, at + Vector3(0, y + pm.size.y / 2.0, 0), wall, t0)
	for sgn: float in [-1.0, 1.0]:
		_cube(list, Vector3(len, 0.08, d + 0.18), at + t0 * Vector3(sgn * span / 2.0, y + rise / 2.0 + 0.02, 0),
			roof if sgn > 0 else roof.lightened(0.08), t0 * Basis(Vector3.BACK, -sgn * slope))
	_cube(list, Vector3(0.1, 0.07, d + 0.2), at + Vector3(0, y + rise + 0.04, 0), roof.darkened(0.18), t0)


## A small house looking towards -z. Same look = same shared mesh.
func _house_mesh(kind: int, roof: Color) -> ArrayMesh:
	var key := "%d-%s" % [kind, roof.to_html()]
	if house_meshes.has(key):
		return house_meshes[key]
	var list := []
	var wall: Color = WALL_COLORS[kind % WALL_COLORS.size()]
	var w: float = [1.12, 0.96, 1.16, 1.0][kind]
	var d: float = [0.84, 1.0, 0.8, 0.96][kind]
	var h: float = [0.42, 0.5, 0.38, 0.46][kind]
	_cube(list, Vector3(w + 0.08, 0.08, d + 0.08), Vector3(0, 0.04, 0), Color(0.72, 0.7, 0.68))
	_cube(list, Vector3(w, h, d), Vector3(0, h / 2.0, 0), wall)
	match kind:
		0:
			_gable(list, d, w, h, 0.4, roof, wall, true)
		1:
			_gable(list, w, d, h, 0.42, roof, wall, false)
		2:
			_gable(list, d, w, h, 0.36, roof, wall, true)
			_gable(list, 0.46, d * 0.5 + 0.08, h, 0.28, roof, wall, false, Vector3(0.28, 0, -d * 0.25 - 0.04))
		3:
			_tube(list, 0.84, 0.16, 0.42, Vector3(0, h + 0.21, 0), roof, 4)
			list[-1][1] = Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(0, h + 0.21, 0))
			_cube(list, Vector3(0.24, 0.06, 0.24), Vector3(0, h + 0.44, 0), roof.darkened(0.18))
	_cube(list, Vector3(0.22, 0.3, 0.05), Vector3(0, 0.19, -d / 2.0 - 0.01), Color(0.55, 0.35, 0.22))
	var glass := Color(0.55, 0.8, 0.95)
	for x: float in [-w * 0.33, w * 0.33]:
		for z: float in [-d / 2.0, d / 2.0]:
			_cube(list, Vector3(0.21, 0.21, 0.04), Vector3(x, 0.26, z), Color.WHITE)
			_cube(list, Vector3(0.15, 0.15, 0.06), Vector3(x, 0.26, z), glass)
	for x: float in [-w / 2.0, w / 2.0]:
		_cube(list, Vector3(0.04, 0.21, 0.21), Vector3(x, 0.26, 0), Color.WHITE)
		_cube(list, Vector3(0.06, 0.15, 0.15), Vector3(x, 0.26, 0), glass)
	_cube(list, Vector3(0.15, 0.4, 0.15), Vector3(-0.3, h + 0.32, 0.2), Color(0.8, 0.5, 0.4))
	_cube(list, Vector3(0.2, 0.06, 0.2), Vector3(-0.3, h + 0.53, 0.2), Color(0.95, 0.92, 0.88))
	var mesh := _bake(list)
	house_meshes[key] = mesh
	return mesh


func _main_mesh() -> ArrayMesh:
	if house_meshes.has("main"):
		return house_meshes["main"]
	var list := []
	var wall := Color(1.0, 0.97, 0.9)
	var gold := Color(1.0, 0.76, 0.16)
	_cube(list, Vector3(1.4, 0.1, 1.06), Vector3(0, 0.05, 0), Color(0.78, 0.74, 0.68))
	_cube(list, Vector3(1.3, 0.56, 0.94), Vector3(0, 0.28, 0), wall)
	_gable(list, 0.94, 1.3, 0.56, 0.44, gold, wall, true)
	_cube(list, Vector3(0.56, 0.62, 0.3), Vector3(0, 0.31, -0.5), wall)
	_gable(list, 0.56, 0.7, 0.6, 0.36, gold, wall, false, Vector3(0, 0, -0.32))
	_cube(list, Vector3(0.28, 0.36, 0.05), Vector3(0, 0.24, -0.66), Color(0.75, 0.25, 0.2))
	for x: float in [-0.46, 0.46]:
		for z: float in [-0.47, 0.47]:
			_cube(list, Vector3(0.24, 0.26, 0.04), Vector3(x, 0.32, z), Color.WHITE)
			_cube(list, Vector3(0.17, 0.19, 0.06), Vector3(x, 0.32, z), Color(0.55, 0.8, 0.95))
	_cube(list, Vector3(0.17, 0.42, 0.17), Vector3(-0.42, 0.92, 0.18), Color(0.8, 0.5, 0.4))
	_cube(list, Vector3(0.22, 0.06, 0.22), Vector3(-0.42, 1.14, 0.18), Color(0.95, 0.92, 0.88))
	_cube(list, Vector3(0.06, 0.8, 0.06), Vector3(0, 1.35, 0), Color.WHITE)
	_ball(list, 0.06, Vector3(0, 1.77, 0), gold)
	var mesh := _bake(list)
	house_meshes["main"] = mesh
	return mesh


## Trees, fountain and flower beds for the player's own island.
func _garden_mesh(kind: String) -> ArrayMesh:
	if house_meshes.has(kind):
		return house_meshes[kind]
	var list := []
	var bark := Color(0.55, 0.38, 0.25)
	match kind:
		"trees":
			for t3 in [Vector3(-0.42, 0.34, -0.4), Vector3(0.44, 0.4, -0.2), Vector3(-0.2, 0.3, 0.46)]:
				_tube(list, 0.07, 0.06, 0.4, Vector3(t3.x, 0.2, t3.z), bark, 6)
				_ball(list, t3.y, Vector3(t3.x, 0.62, t3.z), Color(0.36, 0.64, 0.28), 0.95)
				_ball(list, t3.y * 0.66, Vector3(t3.x + 0.12, 0.8, t3.z + 0.12), Color(0.42, 0.7, 0.3), 0.95)
		"pines":
			for t3 in [Vector3(-0.45, 0.36, -0.42), Vector3(0.42, 0.42, -0.3), Vector3(-0.38, 0.32, 0.45), Vector3(0.45, 0.34, 0.5)]:
				_tube(list, 0.07, 0.07, 0.3, Vector3(t3.x, 0.12, t3.z), bark, 6)
				_tube(list, t3.y, 0.1, 0.45, Vector3(t3.x, 0.45, t3.z), Color(0.2, 0.52, 0.36), 9)
				_tube(list, t3.y * 0.72, 0.0, 0.5, Vector3(t3.x, 0.82, t3.z), Color(0.27, 0.6, 0.4), 9)
		"fountain":
			_tube(list, 0.92, 0.92, 0.06, Vector3(0, 0.03, 0), Color(0.93, 0.82, 0.6), 20)
			_tube(list, 0.62, 0.62, 0.22, Vector3(0, 0.11, 0), Color(0.88, 0.88, 0.9), 16)
			_tube(list, 0.52, 0.52, 0.02, Vector3(0, 0.225, 0), Color(0.35, 0.75, 0.92), 16)
			_tube(list, 0.12, 0.08, 0.4, Vector3(0, 0.4, 0), Color(0.88, 0.88, 0.9), 8)
			_tube(list, 0.1, 0.26, 0.1, Vector3(0, 0.62, 0), Color(0.88, 0.88, 0.9), 12)
			_ball(list, 0.17, Vector3(0, 0.7, 0), Color(0.6, 0.88, 0.97), 0.7)
		"garden":
			for z: float in [-0.5, 0.0, 0.5]:
				_cube(list, Vector3(1.5, 0.08, 0.3), Vector3(0, 0.04, z), Color(0.55, 0.38, 0.25))
				for x in 6:
					_ball(list, 0.1, Vector3(-0.62 + x * 0.25, 0.14, z), FLOWERS[(x + int(z * 2.0) + 3) % 3])
	var mesh := _bake(list)
	house_meshes[kind] = mesh
	return mesh


## Puts a house into the world. Returns its record (own material for the grey effect).
func _place_house(mesh: Mesh, holder: Node3D, z: float) -> Dictionary:
	var sm := ShaderMaterial.new()
	sm.shader = house_shader
	sm.set_shader_parameter("grey", 0.0)
	var mi := _show_mesh(mesh, sm, holder)
	mi.position = Vector3(0, TOP, z)
	return {"mat": sm, "node": holder}


## An ordinary house at a dead end, facing its road.
func _build_house(pivot: Node3D, m: int, i: int) -> void:
	var holder := Node3D.new()
	pivot.add_child(holder)
	holder.rotation.y = -PI / 2.0 * _exit_dir(m)
	var kind := rng.randi_range(0, 3)
	var rec := _place_house(_house_mesh(kind, ROOF_COLORS[houses.size() % ROOF_COLORS.size()]), holder, 0.2)
	rec["smoke"] = _add_smoke(holder, Vector3(-0.3, 1.2, 0.4))
	rec["on"] = true
	houses[i] = rec
	_set_house(rec, false, false)


## Grey and quiet until connected; then colour, a hop, a sound and smoke.
func _set_house(rec: Dictionary, on: bool, animate: bool, delay := 0.0) -> void:
	if rec["on"] == on:
		return
	rec["on"] = on
	var g := 0.0 if on else 1.0
	var sm: ShaderMaterial = rec["mat"]
	var n: Node3D = rec["node"]
	if rec.get("tween") and (rec["tween"] as Tween).is_valid():
		(rec["tween"] as Tween).kill()
	n.position.y = 0.0
	(rec["smoke"] as CPUParticles3D).emitting = on
	if not animate:
		sm.set_shader_parameter("grey", g)
		return
	# The tween belongs to the house, so it ends together with it.
	var tw := n.create_tween()
	rec["tween"] = tw
	if on:
		tw.tween_interval(delay + 0.05)
		tw.tween_callback(func():
			snd_link.pitch_scale = rng.randf_range(1.0, 1.25)
			snd_link.play())
	tw.tween_property(sm, "shader_parameter/grey", g, 0.25)
	if on:
		tw.parallel().tween_property(n, "position:y", 0.4, 0.12).set_ease(Tween.EASE_OUT)
		tw.tween_property(n, "position:y", 0.0, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _build_main_house(pivot: Node3D, m: int) -> void:
	var holder := Node3D.new()
	pivot.add_child(holder)
	holder.rotation.y = -PI / 2.0 * _exit_dir(m)
	_place_house(_main_mesh(), holder, 0.1)
	# The flag always leans towards the player.
	flag = Node3D.new()
	holder.add_child(flag)
	flag.position = Vector3(0, TOP + 1.6, 0.1)
	flag.set_meta("base", -holder.rotation.y)
	flag.rotation.x = -0.8
	var cloth := _box(Vector3(0.52, 0.32, 0.03), mat_flag, Vector3(0.28, 0, 0), flag)
	cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_smoke(holder, Vector3(-0.42, 1.35, 0.28))


## Paints the connected road gold; new tiles light up one after another.
func _light_roads(lit: Dictionary, order: Array[int], parent: Dictionary) -> Dictionary:
	var depth := {}
	var first := 9999
	for c in order:
		depth[c] = 0 if parent[c] < 0 else depth[parent[c]] + 1
		if not tile_lit[c]:
			first = mini(first, depth[c])
	var delays := {}
	for i in GW * GH:
		var on := lit.has(i)
		if on == tile_lit[i]:
			continue
		tile_lit[i] = on
		var old = lit_tweens[i]
		if old != null and (old as Tween).is_valid():
			(old as Tween).kill()
		if _building:
			tile_mats[i].set_shader_parameter("lit", 1.0 if on else 0.0)
			continue
		var tw := pivots[i].create_tween()
		if on:
			delays[i] = 0.06 + (depth[i] - first) * 0.055
			tw.tween_interval(delays[i])
		tw.tween_property(tile_mats[i], "shader_parameter/lit", 1.0 if on else 0.0, 0.18)
		lit_tweens[i] = tw
	return delays


func _refresh() -> void:
	var res := _bfs(source)
	var lit := {}
	for c in res["order"]:
		lit[c] = true
	var delays := _light_roads(lit, res["order"], res["parent"])
	for i in houses:
		_set_house(houses[i], lit.has(i), not _building, delays.get(i, 0.0))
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

## Moves the camera so that the whole island fits between the top and bottom buttons.
func _fit_camera() -> void:
	if camera == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var area := Rect2(10, 150, vp.x - 20, vp.y - 150 - 180)
	var pts: Array[Vector3] = []
	var hw := view_w * TILE / 2.0 + 0.25
	var hh := view_h * TILE / 2.0 + 0.25
	if mode == "game":
		area.position.y = 160 if daily or level > 2 else 230
		area.end.y = vp.y - 175
		for x: float in [-hw, hw]:
			for z: float in [-hh, hh]:
				pts.append(Vector3(x, 0.1, z))
		pts.append(Vector3(0, 1.1, -hh + 0.5))
	else:
		# These islands may turn, so a circle has to fit.
		area = Rect2(-20, 500, vp.x + 40, vp.y - 500 - 595)
		if mode == "island":
			area = Rect2(0, 200, vp.x, vp.y - 200 - 440)
		for k in 16:
			pts.append(Vector3(cos(k * TAU / 16.0) * hw * 1.22, 0.2, sin(k * TAU / 16.0) * hh * 1.22))
	var near := 5.0
	var far := 120.0
	for _i in 24:
		var mid := (near + far) / 2.0
		var box := _screen_box(pts, mid, vp)
		if box.size.x <= area.size.x and box.size.y <= area.size.y:
			far = mid
		else:
			near = mid
	cam_distance = far
	var pitch := deg_to_rad(CAM_PITCH)
	var shot := _screen_box(pts, far, vp)
	var focal := vp.x / 2.0 / tan(deg_to_rad(camera.fov) / 2.0)
	# Sliding the lens keeps the picture straight while centring the island.
	camera.position = Vector3(0, sin(pitch), cos(pitch)) * far
	camera.rotation = Vector3(-pitch, 0, 0)
	var shift := (area.get_center().y - shot.get_center().y) * far / focal
	camera.position += camera.basis.y * shift
	sun.directional_shadow_max_distance = far + maxf(hw, hh) + 4.0


## Where the points land on screen for a camera at distance d.
func _screen_box(pts: Array[Vector3], d: float, vp: Vector2) -> Rect2:
	var pitch := deg_to_rad(CAM_PITCH)
	var focal := vp.x / 2.0 / tan(deg_to_rad(camera.fov) / 2.0)
	var up := Vector3(0, cos(pitch), -sin(pitch))
	var back := Vector3(0, sin(pitch), cos(pitch))
	var box := Rect2()
	for k in pts.size():
		var z := d - pts[k].dot(back)
		var p := vp / 2.0 + Vector2(pts[k].x, -pts[k].dot(up)) * focal / z
		box = Rect2(p, Vector2.ZERO) if k == 0 else box.expand(p)
	return box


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
		var w := pivots[i].create_tween()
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
	var tw := p.create_tween().set_parallel(true)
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
	_log("win level %d" % level)
	pointer.visible = false
	tutorial_label.visible = false
	_buzz(60)
	var res := _bfs(source)
	var order: Array[int] = res["order"]
	var parent: Dictionary = res["parent"]
	for k in order.size():
		var p: Node3D = pivots[order[k]]
		var tw := p.create_tween()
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
	win_tween = create_tween()
	win_tween.tween_interval(start_delay + 1.6)
	win_tween.tween_callback(func():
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
	var p0 := _cell_pos(path[0]) + Vector3(0, TOP, 0)
	var p1 := _cell_pos(path[1]) + Vector3(0, TOP, 0)
	holder.position = p0
	holder.rotation.y = atan2(-(p1.x - p0.x), -(p1.z - p0.z))
	holder.visible = false
	# Owned by the truck: stops by itself when the level is cleared.
	var tw := holder.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(holder.show)
	for k in range(1, path.size()):
		var target := _cell_pos(path[k]) + Vector3(0, TOP, 0)
		var prev := _cell_pos(path[k - 1]) + Vector3(0, TOP, 0)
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
	home_plots.clear()
	for i in HOME_W * HOME_H:
		var plot := Node3D.new()
		home.add_child(plot)
		plot.position = _home_pos(i)
		home_plots.append(plot)
		_ground(plot, 0, (i % HOME_W + i / HOME_W) % 2 == 1, false, false)
		if i < home_built + HOME_GIFT:
			_home_item(plot, i, false)


func _home_item(plot: Node3D, i: int, animate: bool) -> void:
	var name: String = HOME_ITEMS[i]
	var holder := Node3D.new()
	plot.add_child(holder)
	match name:
		"house":
			_place_house(_house_mesh(i % 4, ROOF_COLORS[i % 3]), holder, 0.0)
			holder.rotation.y = PI
			_add_smoke(holder, Vector3(-0.3, 1.2, 0.2))
		"main":
			_place_house(_main_mesh(), holder, 0.0)
			holder.rotation.y = PI
			_add_smoke(holder, Vector3(-0.42, 1.35, 0.18))
		_:
			_show_mesh(_garden_mesh(name), mat_paint, holder).position.y = TOP
	if animate:
		holder.scale = Vector3.ONE * 0.01
		holder.create_tween().tween_property(holder, "scale", Vector3.ONE, 0.45) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _update_island_ui() -> void:
	if home_info == null:
		return
	if home_built >= HOME_ITEMS.size() - HOME_GIFT:
		home_info.text = t("complete")
		build_button.visible = false
		return
	build_button.visible = true
	home_info.text = t("built") % [home_built, HOME_ITEMS.size() - HOME_GIFT, coins]
	build_button.text = t("build") % _home_price(home_built)


func _on_build() -> void:
	if home_built >= HOME_ITEMS.size() - HOME_GIFT:
		return
	var price := _home_price(home_built)
	if coins < price:
		_flash(home_info)
		home_info.text = t("need") % price
		return
	coins -= price
	var spot := home_built + HOME_GIFT
	_home_item(home_plots[spot], spot, true)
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
	island_grass.visible = false
	for c in get_children():
		if c is MeshInstance3D and c.material_override == water:
			c.visible = false
	GW = 1
	GH = 1
	board = Node3D.new()
	add_child(board)
	var pivot := Node3D.new()
	board.add_child(pivot)
	_ground(pivot, 4, false, true, false).set_shader_parameter("lit", 1.0)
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
	tile_shader = load("res://tile.gdshader")


func _mat(c: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _make_materials() -> void:
	mat_earth = _mat(Color(0.62, 0.44, 0.28))
	mat_sand = _mat(Color(0.98, 0.87, 0.62))
	mat_grass = _mat(Color(0.45, 0.69, 0.29))
	mat_white = _mat(Color(0.97, 0.96, 0.92))
	mat_paint = ShaderMaterial.new()
	mat_paint.shader = house_shader
	mat_paint.set_shader_parameter("grey", 0.0)
	mat_flag = _mat(Color(0.9, 0.2, 0.2))
	mat_smoke = _mat(Color(0.92, 0.92, 0.95))
	mat_smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_smoke.vertex_color_use_as_albedo = true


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
	env.ambient_light_color = Color(0.66, 0.78, 1.0)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env_node.environment = env
	add_child(env_node)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -35, 0)
	sun.light_color = Color(1.0, 0.95, 0.84)
	sun.light_energy = 0.46
	sun.shadow_enabled = true
	# One shadow layer instead of four: a third fewer draw calls.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_blur = 1.4
	add_child(sun)

	rig = Node3D.new()
	add_child(rig)
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 24
	camera.near = 1.0
	rig.add_child(camera)

	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(90, 90)
	sea.mesh = plane
	water = ShaderMaterial.new()
	water.shader = load("res://water.gdshader")
	sea.material_override = water
	sea.position = Vector3(0, -0.72, 0)
	add_child(sea)

	var land := Node3D.new()
	add_child(land)
	island_sand = _show_mesh(null, mat_sand, land, false)
	island_sand.position.y = -0.36
	island_earth = _show_mesh(null, mat_earth, land)
	island_earth.position.y = -0.1
	island_grass = _show_mesh(null, mat_grass, land, false)
	island_grass.position.y = 0.09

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
	p.amount = 4
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.lifetime = 2.4
	p.preprocess = 2.4
	var puff := SphereMesh.new()
	puff.radius = 0.1
	puff.height = 0.2
	puff.radial_segments = 8
	puff.rings = 4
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
		var list := []
		_cube(list, Vector3(0.5, 0.22, 1.2), Vector3(0, 0.05, 0), Color(0.75, 0.42, 0.26))
		_cube(list, Vector3(0.44, 0.06, 1.1), Vector3(0, 0.18, 0), Color.WHITE)
		_cube(list, Vector3(0.05, 1.3, 0.05), Vector3(0, 0.8, 0.05), Color(0.6, 0.4, 0.26))
		var pm := PrismMesh.new()
		pm.size = Vector3(0.8, 1.1, 0.02)
		pm.left_to_right = 0.0
		_piece(list, pm, Vector3(0, 0.85, 0.08), Color.WHITE, Basis(Vector3.UP, PI / 2.0))
		_show_mesh(_bake(list), mat_paint, b, false)
		boats.append({"node": b, "r": 13.0 + k * 2.5, "a": k * PI + 0.6, "speed": 0.04 + k * 0.015})


func _process(delta: float) -> void:
	if rig == null or pointer == null:
		return
	var tm := Time.get_ticks_msec() / 1000.0
	trace_timer += delta
	if trace_timer > 3.0:
		trace_timer = 0.0
		_log_load()
	if mode == "menu":
		rig.rotation.y += delta * 0.12
	if is_instance_valid(flag):
		flag.rotation.y = flag.get_meta("base") + sin(tm * 3.0) * 0.3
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


## Shown on the next start if the game died last time.
func _show_crash(text: String) -> void:
	var center := CenterContainer.new()
	_full(center)
	center.mouse_filter = Control.MOUSE_FILTER_STOP
	menu.get_parent().add_child(center)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _panel_style(Color(1, 1, 1, 0.98)))
	center.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	p.add_child(vb)
	for row in [[t("crash"), 34, Color(0.85, 0.4, 0.2)], [t("crash_note"), 26, Color(0.3, 0.38, 0.45)], [text, 20, Color(0.2, 0.25, 0.3)]]:
		var l := _label(row[0], row[1], row[2])
		l.custom_minimum_size.x = 600
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(l)
	var copy := _button(t("copy"), Color(0.36, 0.75, 0.35), 34, Vector2(0, 90), func(): pass)
	copy.pressed.connect(func():
		DisplayServer.clipboard_set(text)
		copy.text = t("copied"))
	vb.add_child(copy)
	vb.add_child(_button(t("close"), Color(0.9, 0.93, 0.96), 34, Vector2(0, 90), center.queue_free))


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

extends Node

## Global app singleton: input map, UI theme, save data, audio playback.

const SAVE_PATH := "user://garden.cfg"
const PROFILE_HEADER := "; garden-v1 "
const PROFILE_WRITE_ERROR := "未能保存进度，请检查存储空间和写入权限。"

const C := {
	"cream": Color("#f3ecd9"),
	"paper": Color("#e7ddc6"),
	"ink": Color("#20241b"),
	"deep": Color("#0f1d16"),
	"forest": Color("#274535"),
	"leaf": Color("#648e4d"),
	"leaf_hi": Color("#85ae66"),
	"gold": Color("#d8b25e"),
	"gold_hi": Color("#f2d38a"),
	"danger": Color("#c45a48"),
	"ice": Color("#98cedb"),
	"shadow": Color(0.04, 0.06, 0.045, 0.74),
}

var font_body: FontFile
var font_bold: FontFile
var theme: Theme

var transient_profile := false
signal profile_notice_changed
var profile_notice := "":
	set(value):
		if value != profile_notice:
			profile_notice = value
			profile_notice_changed.emit()
var _profile_path := SAVE_PATH
var _read_only := false
var _save_pending := false
var save := {
	"stars": {},
	"best": {},
	"unlocked": 0,
	"picks": {},
	"endless_best": 0,
	"endless_runs": 0,
	"coins": 0,
	"purse_quarters": 0,
	"upgrades": {},
	"seen": [],
}
var settings := {
	"sensitivity": 0.0022,
	"volume": 0.7,
	"music": 0.7,
	"invert_y": false,
	"shake": true,
	"steady": false,
	"lightweight": false,
	"fov": 80.0,
}

var _sfx: Dictionary = {}
var _p2d: Array[AudioStreamPlayer] = []
var _p3d: Array[AudioStreamPlayer3D] = []
var _i2d := 0
var _i3d := 0
var _wind: AudioStreamPlayer
var _music: AudioStreamPlayer
var _music_tween: Tween
var _music_track := ""
var _save_timer: Timer

## One track, three readings: the menu plays it straight, the daytime battle
## sits a little under the mix, and the night levels drop the pitch so the same
## melody reads as uneasy instead of cheerful.
const MUSIC_TRACKS := {
	"menu": {"pitch": 1.0, "db": -6.0},
	"day": {"pitch": 1.0, "db": -9.0},
	"night": {"pitch": 0.91, "db": -10.0},
	"endless": {"pitch": 1.05, "db": -8.0},
}

const SFX_NAMES := [
	"click", "select", "deny", "plant", "dig", "shoot", "hit", "chomp",
	"explode", "shove", "freeze", "sun", "groan1", "groan2", "groan3",
	"wave", "mower", "step_grass", "step_wood", "step_water", "win", "lose",
	"door_open", "door_close", "chimney", "coin",
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	_setup_fonts()
	_build_theme()
	# Developer runs use a fresh profile and never open the player's save.
	var test_audio := false
	for arg in OS.get_cmdline_user_args():
		var option := arg.trim_prefix("--")
		if option.get_slice("=", 0) in ["test", "sim", "shot", "walk"] and "=" in option:
			transient_profile = true
		if option == "test=audio":
			test_audio = true
	if not transient_profile:
		_load_save()
	# Fast simulations don't advance the sound mixer between ticks.
	if not transient_profile or test_audio:
		_setup_audio()
	DisplayServer.window_set_title("花园防线 3D")


# --- input -----------------------------------------------------------------

func _add_key(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	InputMap.action_add_event(action, ev)


func _add_mouse(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func _setup_input() -> void:
	_add_key("move_forward", KEY_W)
	_add_key("move_forward", KEY_UP)
	_add_key("move_back", KEY_S)
	_add_key("move_back", KEY_DOWN)
	_add_key("move_left", KEY_A)
	_add_key("move_left", KEY_LEFT)
	_add_key("move_right", KEY_D)
	_add_key("move_right", KEY_RIGHT)
	_add_key("jump", KEY_SPACE)
	_add_key("sprint", KEY_SHIFT)
	_add_key("interact", KEY_E)
	_add_key("shove", KEY_F)
	_add_mouse("shove", MOUSE_BUTTON_RIGHT)
	_add_key("dig", KEY_Q)
	_add_key("plant", KEY_R)
	_add_mouse("plant", MOUSE_BUTTON_LEFT)
	_add_key("grid", KEY_TAB)
	_add_key("hurry", KEY_T)
	_add_key("pause", KEY_ESCAPE)
	for i in range(9):
		_add_key("slot_%d" % (i + 1), KEY_1 + i)


# --- fonts / theme ---------------------------------------------------------

func _setup_fonts() -> void:
	font_body = load("res://fonts/NotoSansSC.otf") as FontFile
	font_bold = load("res://fonts/NotoSansSC-Bold.otf") as FontFile
	if font_body:
		font_body.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		font_body.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	if font_bold:
		font_bold.antialiasing = TextServer.FONT_ANTIALIASING_GRAY


func _sb(color: Color, radius := 8, border := 0, border_color := Color.TRANSPARENT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	if border > 0:
		sb.set_border_width_all(border)
		sb.border_color = border_color
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.anti_aliasing = true
	# A shallow warm-black shadow gives panels and buttons the weight of
	# printed labels instead of flat translucent glass.
	if color.a > 0.2 and radius >= 8:
		sb.shadow_color = Color(0.025, 0.035, 0.025, 0.32)
		sb.shadow_size = 5
		sb.shadow_offset = Vector2(0, 2)
	return sb


func _build_theme() -> void:
	theme = Theme.new()
	theme.default_font = font_body
	theme.default_font_size = 16

	theme.set_stylebox("panel", "Panel", _sb(Color(0.055, 0.095, 0.073, 0.91), 16, 1, Color(0.72, 0.59, 0.34, 0.38)))
	theme.set_stylebox("panel", "PanelContainer", _sb(Color(0.06, 0.105, 0.08, 0.94), 18, 1, Color(0.76, 0.63, 0.37, 0.34)))

	var b_normal := _sb(Color("#294634"), 12, 1, Color("#9a8353"))
	var b_hover := _sb(Color("#385b42"), 12, 1, Color("#d8b668"))
	var b_press := _sb(Color("#20382a"), 12, 2, Color("#eed08a"))
	var b_disabled := _sb(Color("#252c25"), 12, 1, Color("#485244"))
	var b_focus := _sb(Color(0, 0, 0, 0), 12, 2, Color("#e4c173"))
	for t in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", t, b_normal)
		theme.set_stylebox("hover", t, b_hover)
		theme.set_stylebox("pressed", t, b_press)
		theme.set_stylebox("disabled", t, b_disabled)
		theme.set_stylebox("focus", t, b_focus)
		theme.set_color("font_color", t, Color("#f4eddc"))
		theme.set_color("font_hover_color", t, Color("#fff9ea"))
		theme.set_color("font_pressed_color", t, Color("#ffe5a6"))
		theme.set_color("font_disabled_color", t, Color("#8b9384"))
		theme.set_font_size("font_size", t, 18)

	theme.set_color("font_color", "Label", Color("#f2ebda"))
	theme.set_color("font_shadow_color", "Label", Color(0.02, 0.03, 0.02, 0.5))
	theme.set_constant("shadow_offset_x", "Label", 0)
	theme.set_constant("shadow_offset_y", "Label", 2)

	theme.set_stylebox("background", "ProgressBar", _sb(Color(0.035, 0.065, 0.05, 0.88), 8))
	theme.set_stylebox("fill", "ProgressBar", _sb(Color("#6e9a53"), 8))
	theme.set_font_size("font_size", "ProgressBar", 14)

	theme.set_color("font_color", "RichTextLabel", Color("#f2ebda"))
	theme.set_stylebox("normal", "RichTextLabel", _sb(Color(0, 0, 0, 0), 0))

	var ck_empty := _sb(Color(0, 0, 0, 0), 6)
	ck_empty.content_margin_left = 2
	theme.set_stylebox("normal", "CheckBox", ck_empty)
	theme.set_stylebox("pressed", "CheckBox", ck_empty)
	theme.set_stylebox("hover", "CheckBox", _sb(Color(1, 1, 1, 0.07), 6))
	theme.set_stylebox("disabled", "CheckBox", ck_empty)
	theme.set_font_size("font_size", "CheckBox", 16)
	theme.set_color("font_color", "CheckBox", Color("#e8e0cc"))
	theme.set_color("font_hover_color", "CheckBox", Color("#fff7e4"))

	theme.set_stylebox("slider", "HSlider", _sb(Color(0.075, 0.12, 0.085, 0.94), 4))
	theme.set_stylebox("grabber_area", "HSlider", _sb(Color("#6e9a53"), 4))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _sb(Color("#9cc478"), 4))


func title(text: String, size := 34, color := C["cream"]) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font_bold)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", max(0, int(size * 0.14)))
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.05, 0.85))
	return l


# --- audio -----------------------------------------------------------------

func _setup_audio() -> void:
	if AudioServer.get_bus_index("GardenFX") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "GardenFX")
	refresh_effects_volume()
	for n in SFX_NAMES:
		var path := "res://audio/%s.wav" % n
		if ResourceLoader.exists(path):
			_sfx[n] = load(path)
	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.bus = "GardenFX"
		add_child(p)
		_p2d.append(p)
	var holder := Node3D.new()
	holder.name = "SpatialSfx"
	add_child(holder)
	for i in range(12):
		var p := AudioStreamPlayer3D.new()
		p.bus = "GardenFX"
		p.max_distance = 26.0
		p.unit_size = 6.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		holder.add_child(p)
		_p3d.append(p)
	_wind = AudioStreamPlayer.new()
	_wind.stream = load("res://audio/wind.wav")
	_wind.bus = "GardenFX"
	_wind.volume_db = -22.0
	add_child(_wind)
	_wind.play()

	_music = AudioStreamPlayer.new()
	_music.name = "Music"
	if AudioServer.get_bus_index("GardenMusic") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "GardenMusic")
	_music.bus = "GardenMusic"
	AudioServer.set_bus_mute(AudioServer.get_bus_index("GardenMusic"), settings.music <= 0.0)
	var track := load("res://audio/music/theme.mp3")
	if track is AudioStreamMP3:
		(track as AudioStreamMP3).loop = true
		(track as AudioStreamMP3).loop_offset = 0.0
	_music.stream = track
	_music.volume_db = -46.0
	add_child(_music)


## Cross-fades to `track` (menu / day / night / endless). Calling it with the
## track that is already playing is a no-op, so state changes are cheap.
func play_music(track: String) -> void:
	if _music == null or _music.stream == null:
		return
	if track == _music_track and _music.playing:
		return
	_music_track = track
	var cfg: Dictionary = MUSIC_TRACKS.get(track, MUSIC_TRACKS["day"])
	_music.pitch_scale = float(cfg["pitch"])
	var target := float(cfg["db"]) + music_gain_db()
	if not _music.playing:
		_music.volume_db = minf(-46.0, target)
		_music.play()
	if _music_tween and _music_tween.is_running():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", target, 1.2).set_trans(Tween.TRANS_SINE)


func stop_music(fade := 0.8) -> void:
	_music_track = ""
	if _music == null or not _music.playing:
		return
	if _music_tween and _music_tween.is_running():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_db", -46.0, fade).set_trans(Tween.TRANS_SINE)
	_music_tween.tween_callback(func() -> void:
		if _music != null:
			_music.stop()
	)


## Re-applies the music slider without restarting the track.
func refresh_music_volume() -> void:
	if _music == null:
		return
	AudioServer.set_bus_mute(AudioServer.get_bus_index("GardenMusic"), settings.music <= 0.0)
	if not _music.playing:
		return
	if _music_tween and _music_tween.is_running():
		_music_tween.kill()
	var cfg: Dictionary = MUSIC_TRACKS.get(_music_track, MUSIC_TRACKS["day"])
	_music.volume_db = float(cfg["db"]) + music_gain_db()


func music_gain_db() -> float:
	return linear_to_db(clampf(float(settings.music), 0.0001, 1.0))


func refresh_effects_volume() -> void:
	var bus := AudioServer.get_bus_index("GardenFX")
	if bus >= 0:
		AudioServer.set_bus_mute(bus, settings.volume <= 0.0)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.0001, settings.volume)))


## Stop playback before the scene tree shuts down so the mixer can release it.
func stop_playback() -> void:
	if _music_tween and _music_tween.is_running():
		_music_tween.kill()
	for player in _p2d:
		player.stop()
	for player in _p3d:
		player.stop()
	set_wind(false)
	if _music != null:
		_music.stop()
	_sfx.clear()


func _exit_tree() -> void:
	# Child timers have already left the tree when the singleton exits.
	if _save_pending:
		persist()
	if _wind != null:
		_wind.stop()
		_wind.stream = null
		_wind = null
	if _music != null:
		_music.stop()
		_music.stream = null
		_music = null
	_sfx.clear()


func sfx(name: String, db := 0.0, pitch := 1.0) -> void:
	var s: AudioStream = _sfx.get(name)
	if s == null or _p2d.is_empty():
		return
	var p := _p2d[_i2d % _p2d.size()]
	_i2d += 1
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


func sfx_at(name: String, pos: Vector3, db := -4.0, pitch := 1.0) -> void:
	var s: AudioStream = _sfx.get(name)
	if s == null or _p3d.is_empty():
		return
	var p := _p3d[_i3d % _p3d.size()]
	_i3d += 1
	p.stream = s
	p.global_position = pos
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


func set_wind(on: bool) -> void:
	if _wind == null:
		return
	if on and not _wind.playing:
		_wind.play()
	elif not on and _wind.playing:
		_wind.stop()


# --- save ------------------------------------------------------------------

func _read_profile(path: String) -> ConfigFile:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var body := file.get_as_text()
	file.close()
	# Old files are plain ConfigFiles. A first-line comment keeps new files
	# compatible while detecting a truncated but otherwise parseable prefix.
	if body.begins_with(PROFILE_HEADER):
		var newline := body.find("\n")
		if newline < 0:
			return null
		var header := body.left(newline)
		body = body.substr(newline + 1)
		if header != PROFILE_HEADER + body.sha256_text():
			return null
	var cfg := ConfigFile.new()
	if cfg.parse(body) != OK:
		return null
	for k in save:
		if cfg.has_section_key("save", k):
			var raw = cfg.get_value("save", k)
			if typeof(raw) == typeof(save[k]) or (save[k] is int and _valid_number(raw)):
				return cfg
	return null


func _valid_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


func _load_save() -> void:
	if transient_profile:
		return
	var cfg := _read_profile(_profile_path)
	if cfg == null:
		var backup := _profile_path + ".bak"
		if not FileAccess.file_exists(_profile_path) and not FileAccess.file_exists(backup):
			return
		cfg = _read_profile(backup)
		if cfg == null:
			_read_only = true
			profile_notice = "存档无法读取，已保留原文件。本次进度不会保存。"
			return
		profile_notice = "已从备份恢复上次保存的进度。"
		_save_pending = true
	for k in ["stars", "best", "upgrades"]:
		var raw = cfg.get_value("save", k, save[k])
		if raw is Dictionary:
			for id in raw:
				if not id is String or not _valid_number(raw[id]):
					continue
				match k:
					"stars": save.stars[id] = int(clampf(raw[id], 0, 3))
					"best":
						if raw[id] > 0:
							save.best[id] = float(raw[id])
					"upgrades":
						if UPGRADES.has(id):
							save.upgrades[id] = int(clampf(raw[id], 0, upgrade_max(id)))
	var picks = cfg.get_value("save", "picks", {})
	if picks is Dictionary:
		for id in picks:
			if id is String and picks[id] is Array:
				save.picks[id] = _clean_picks(picks[id])
	for k in ["unlocked", "endless_best", "endless_runs", "coins"]:
		var raw = cfg.get_value("save", k, save[k])
		if _valid_number(raw):
			save[k] = int(clampf(raw, 0, 2147483647))
	var remainder = cfg.get_value("save", "purse_quarters", 0)
	if remainder is int:
		save["purse_quarters"] = clampi(remainder, 0, 3)
	var seen_raw = cfg.get_value("save", "seen", save["seen"])
	if seen_raw is Array:
		var known: Array = []
		for kind in seen_raw:
			if kind is String and _listed_species(kind) and not known.has(kind):
				known.append(kind)
		save["seen"] = known
	for k in settings.keys():
		var raw = cfg.get_value("settings", k, settings[k])
		if settings[k] is bool:
			if raw is bool:
				settings[k] = raw
		elif _valid_number(raw):
			match k:
				"sensitivity": settings[k] = clampf(float(raw), 0.0006, 0.006)
				"fov": settings[k] = clampf(float(raw), 65.0, 95.0)
				_: settings[k] = clampf(float(raw), 0.0, 1.0)


func queue_settings_save() -> void:
	if transient_profile or _read_only:
		return
	_save_pending = true
	if _save_timer == null:
		_save_timer = Timer.new()
		_save_timer.one_shot = true
		_save_timer.timeout.connect(persist)
		add_child(_save_timer)
	_save_timer.start(0.28)


func persist() -> void:
	if transient_profile or _read_only:
		return
	if is_instance_valid(_save_timer) and _save_timer.is_inside_tree():
		_save_timer.stop()
	var cfg := ConfigFile.new()
	for k in save.keys():
		cfg.set_value("save", k, save[k])
	for k in settings.keys():
		cfg.set_value("settings", k, settings[k])
	_save_pending = not _write_profile(cfg.encode_to_text())
	if _save_pending:
		profile_notice = PROFILE_WRITE_ERROR
	elif profile_notice == PROFILE_WRITE_ERROR:
		profile_notice = ""


func _write_profile(body: String) -> bool:
	var staged := _profile_path + ".tmp"
	var backup := _profile_path + ".bak"
	var file := FileAccess.open(staged, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(PROFILE_HEADER + body.sha256_text() + "\n" + body)
	file.close()
	if _read_profile(staged) == null:
		return false
	# Never promote a broken primary over the last good backup. On first
	# save seed both copies. Rename only fully written files in this folder.
	var current_ok := _read_profile(_profile_path) != null
	if current_ok or not FileAccess.file_exists(backup):
		var source := _profile_path if current_ok else staged
		var copy := backup + ".tmp"
		if DirAccess.copy_absolute(source, copy) != OK or _read_profile(copy) == null:
			return false
		if DirAccess.rename_absolute(copy, backup) != OK:
			return false
	return DirAccess.rename_absolute(staged, _profile_path) == OK


func stars_for(id: String) -> int:
	return int(save["stars"].get(id, 0))


func record_level(id: String, stars: int, seconds: float) -> void:
	var prev := stars_for(id)
	if stars > prev:
		save["stars"][id] = stars
	var best: float = float(save["best"].get(id, 0.0))
	if best <= 0.0 or seconds < best:
		save["best"][id] = seconds
	persist()


func endless_best() -> int:
	return int(save.get("endless_best", 0))


## Returns true when this run beat the stored record.
func record_endless(waves: int) -> bool:
	save["endless_runs"] = int(save.get("endless_runs", 0)) + 1
	var best := endless_best()
	var beat := waves > best
	if beat:
		save["endless_best"] = waves
	persist()
	return beat


## 钱袋余额：跨对局累计。
func wallet() -> int:
	return int(save.get("coins", 0))


## 对局结算时把金币和钱袋加成的余数一起保存。
func add_coins(n: int, quarters := -1) -> void:
	if n <= 0:
		return
	if quarters >= 0:
		save["purse_quarters"] = quarters % 4
	save["coins"] = wallet() + n
	persist()


func picks_for(id: String) -> Array:
	var raw = save.get("picks", {}).get(id, [])
	return _clean_picks(raw) if raw is Array else []


func _clean_picks(kinds: Array) -> Array:
	var out: Array = []
	for k in kinds:
		if k is String and Data.PLANTS.has(k) and not out.has(k):
			out.append(k)
	return out


func set_picks(id: String, kinds: Array) -> void:
	save["picks"][id] = _clean_picks(kinds)
	persist()


func unlocked_count() -> int:
	return int(save.get("unlocked", 0))


# --- 图鉴 -------------------------------------------------------------------

## Every plant or zombie the gardener has actually met, so the almanac can hide
## things they have not seen yet instead of spoiling the next wave.
func _listed_species(kind: String) -> bool:
	return Data.PLANTS.has(kind) or (Data.ZOMBIES.has(kind) and not Data.ZOMBIES[kind].get("hidden", false))


func mark_seen(kind: String) -> void:
	if not _listed_species(kind):
		return
	var list: Array = save.get("seen", [])
	if list.has(kind):
		return
	list.append(kind)
	save["seen"] = list
	persist()


func seen(kind: String) -> bool:
	return (save.get("seen", []) as Array).has(kind)


func seen_count() -> int:
	return (save.get("seen", []) as Array).size()


func species_total() -> int:
	return Data.PLANTS.size() + Data.zombie_kinds().size()


# --- 商店 --------------------------------------------------------------------

## Permanent upgrades bought with coins — the sink the coin drops were missing.
## Each level of an upgrade is applied at match start, never inside the old save,
## so the numbers stay readable and a fresh profile behaves like the original.
const UPGRADES := {
	"sun_bank": {
		"name": "阳光储蓄",
		"desc": "每局开局额外 +25 阳光",
		"cost": [120, 260, 480],
		"unit": "级",
	},
	"spare_mower": {
		"name": "备用小推车",
		"desc": "每局多一辆应急小推车",
		"cost": [300, 620],
		"unit": "辆",
	},
	"shovel": {
		"name": "铲子回收",
		"desc": "铲除植物返还 25% 阳光",
		"cost": [150, 330],
		"unit": "级",
	},
	"purse": {
		"name": "钱袋衬里",
		"desc": "每捡 4 枚多得 1 枚，零头跨局累计",
		"cost": [200],
		"unit": "级",
	},
}


func upgrade_level(id: String) -> int:
	return int((save.get("upgrades", {}) as Dictionary).get(id, 0))


func upgrade_max(id: String) -> int:
	return (UPGRADES.get(id, {}) as Dictionary).get("cost", []).size()


## -1 once the upgrade is maxed out.
func upgrade_cost(id: String) -> int:
	var costs: Array = (UPGRADES.get(id, {}) as Dictionary).get("cost", [])
	var lv := upgrade_level(id)
	if lv >= costs.size():
		return -1
	return int(costs[lv])


func can_buy_upgrade(id: String) -> bool:
	var c := upgrade_cost(id)
	return c >= 0 and wallet() >= c


func buy_upgrade(id: String) -> bool:
	if not can_buy_upgrade(id):
		return false
	var c := upgrade_cost(id)
	var ups: Dictionary = save.get("upgrades", {})
	ups[id] = upgrade_level(id) + 1
	save["upgrades"] = ups
	save["coins"] = wallet() - c
	persist()
	sfx("coin", -3.0)
	return true


func starting_sun_bonus() -> int:
	return upgrade_level("sun_bank") * 25


func spare_mowers() -> int:
	return upgrade_level("spare_mower")


func shovel_refund() -> float:
	return 0.25 * float(upgrade_level("shovel"))


func coin_multiplier() -> float:
	return 1.0 + 0.25 * float(clampi(upgrade_level("purse"), 0, upgrade_max("purse")))

extends Node
# Player preferences and input map. Saved separately from story progress.
const PATH := "user://settings.cfg"
const ACTIONS := {
	"move_left": ["왼쪽으로 이동", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT]],
	"move_right": ["오른쪽으로 이동", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT]],
	"run": ["달리기", [KEY_SHIFT], [JOY_BUTTON_RIGHT_SHOULDER]],
	"jump": ["뛰어오르기", [KEY_SPACE], [JOY_BUTTON_A]],
	"crouch": ["몸 낮추기", [KEY_S, KEY_DOWN], [JOY_BUTTON_DPAD_DOWN]],
	"dodge": ["구르기", [KEY_Q], [JOY_BUTTON_B]],
	"interact": ["조사 · 대화", [KEY_E, KEY_ENTER], [JOY_BUTTON_X]],
	"ledger": ["장부", [KEY_J], [JOY_BUTTON_Y]],
	"backlog": ["지난 대화", [KEY_L], [JOY_BUTTON_LEFT_SHOULDER]],
	"pause": ["메뉴", [KEY_ESCAPE], [JOY_BUTTON_START]],
}
var master := 0.9
var music := 0.8
var sfx := 0.9
var fullscreen := false
var text_speed := 1.0
var auto_advance := false
var screen_shake := true
var assist := false
var concise := true
var gore := true
var bindings: Dictionary = {}
var last_device_is_pad := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	apply_input_map()
	apply_display()

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		last_device_is_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		last_device_is_pad = false

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	master = clampf(cfg.get_value("audio", "master", master), 0, 1)
	music = clampf(cfg.get_value("audio", "music", music), 0, 1)
	sfx = clampf(cfg.get_value("audio", "sfx", sfx), 0, 1)
	fullscreen = bool(cfg.get_value("video", "fullscreen", fullscreen))
	screen_shake = bool(cfg.get_value("video", "screen_shake", screen_shake))
	text_speed = clampf(cfg.get_value("play", "text_speed", text_speed), 0.5, 3.0)
	auto_advance = bool(cfg.get_value("play", "auto_advance", auto_advance))
	assist = bool(cfg.get_value("play", "assist", assist))
	concise = bool(cfg.get_value("play", "concise", concise))
	gore = bool(cfg.get_value("play", "gore", gore))
	var saved: Variant = cfg.get_value("input", "bindings", {})
	if saved is Dictionary:
		bindings = saved

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master)
	cfg.set_value("audio", "music", music)
	cfg.set_value("audio", "sfx", sfx)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "screen_shake", screen_shake)
	cfg.set_value("play", "text_speed", text_speed)
	cfg.set_value("play", "auto_advance", auto_advance)
	cfg.set_value("play", "assist", assist)
	cfg.set_value("play", "concise", concise)
	cfg.set_value("play", "gore", gore)
	cfg.set_value("input", "bindings", bindings)
	cfg.save(PATH)

func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)

func apply_input_map() -> void:
	for action: String in ACTIONS:
		if InputMap.has_action(action):
			InputMap.erase_action(action)
		InputMap.add_action(action, 0.4)
		var keys: Array = ACTIONS[action][1]
		if bindings.has(action):
			keys = [int(bindings[action])] + keys.slice(1)
		for key: int in keys:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
		for button: int in ACTIONS[action][2]:
			var ev := InputEventJoypadButton.new()
			ev.button_index = button
			InputMap.action_add_event(action, ev)
	var axes := {"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0], "crouch": [JOY_AXIS_LEFT_Y, 1.0]}
	for action: String in axes:
		var ev := InputEventJoypadMotion.new()
		ev.axis = axes[action][0]
		ev.axis_value = axes[action][1]
		InputMap.action_add_event(action, ev)

func rebind(action: String, keycode: int) -> void:
	bindings[action] = keycode
	apply_input_map()
	save_settings()

func reset_bindings() -> void:
	bindings = {}
	apply_input_map()
	save_settings()

# Text for an on-screen prompt, following whichever device was used last.
func key_label(action: String) -> String:
	if last_device_is_pad:
		return {"interact": "X", "jump": "A", "dodge": "B", "ledger": "Y", "run": "RB", "crouch": "↓", "pause": "START", "backlog": "LB", "move_left": "←", "move_right": "→"}.get(action, "?")
	var key: int = int(bindings.get(action, ACTIONS[action][1][0]))
	return OS.get_keycode_string(key).replace("Shift", "Shift")

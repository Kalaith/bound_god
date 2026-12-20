extends Control
## The small HUD: time and speed, the shrine the god stands at with its
## Favour and the god's renown, the divine stock, the crosshair, the block
## hotbar, a message line and the last three prayers. Main pushes a plain
## state dictionary each frame; the HUD never reads the simulation itself.
const Style = preload("res://scripts/presentation/ui/style.gd")
const Registry = preload("res://scripts/world/block_registry.gd")
const Text = preload("res://scripts/core/text.gd")

var _clock: Label
var _shrine: Label
var _stock: Label
var _message: Label
var _hint: Label
var _guide: Label
var _guide_hint: Label
var _prayers: VBoxContainer
var _slots: Array = []
var _slot_labels: Array = []
var _slot_counts: Array = []
var _hotbar: HBoxContainer
var _prompt: Label
var _selected_name: Label
var _message_time: float = 0.0
var _atlas: Texture2D
var _crosshair: Control
var _prayer_keys: Array = []
## Hotbar slot styles, built once per contrast setting rather than every refresh.
var _slot_style: Array = []
var _slot_style_contrast: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_atlas = load("res://assets/blocks_atlas.png")
	var top_left := Style.panel(0.72)
	top_left.name = "StatusPanel"
	top_left.position = Vector2(20, 18)
	add_child(top_left)
	var left_box := VBoxContainer.new()
	left_box.add_theme_constant_override("separation", 4)
	top_left.add_child(left_box)
	_clock = Style.heading("", 24)
	left_box.add_child(_clock)
	_stock = Style.label("", 18, Style.MUTED)
	left_box.add_child(_stock)
	_guide = Style.wrapped("", 19, Style.FAITH)
	_guide.custom_minimum_size.x = 520
	left_box.add_child(_guide)
	_guide_hint = Style.label("", 15, Style.MUTED)
	left_box.add_child(_guide_hint)
	var top_center := Style.panel(0.72)
	top_center.name = "ShrinePanel"
	add_child(top_center)
	_shrine = Style.heading("", 22, Style.FAITH)
	_shrine.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_center.add_child(_shrine)
	_prayers = VBoxContainer.new()
	_prayers.add_theme_constant_override("separation", 6)
	add_child(_prayers)
	_crosshair = Control.new()
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.draw.connect(_draw_crosshair)
	add_child(_crosshair)
	_hotbar = HBoxContainer.new()
	_hotbar.add_theme_constant_override("separation", 6)
	add_child(_hotbar)
	for slot in range(9):
		var box := PanelContainer.new()
		box.custom_minimum_size = Vector2(76, 82)
		box.add_theme_stylebox_override("panel", Style.panel_box(0.7, 8, 6))
		var column := VBoxContainer.new()
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_theme_constant_override("separation", 0)
		box.add_child(column)
		var key := Style.utility(str(slot + 1), 13, Style.MUTED)
		column.add_child(key)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(36, 36)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(icon)
		var count := Style.utility("", 15)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(count)
		_hotbar.add_child(box)
		_slots.append(box)
		_slot_labels.append(icon)
		_slot_counts.append(count)
	_prompt = Style.label("", 20, Style.GOLD)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_constant_override("outline_size", 6)
	_prompt.add_theme_color_override("font_outline_color", Color(Style.INK, 0.8))
	add_child(_prompt)
	_selected_name = Style.label("", 20, Style.GOLD)
	_selected_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_selected_name.add_theme_constant_override("outline_size", 6)
	_selected_name.add_theme_color_override("font_outline_color", Color(Style.INK, 0.75))
	add_child(_selected_name)
	_message = Style.label("", 21)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_message)
	# Ink-outlined so the key hints stay legible over pale meadow.
	_hint = Style.wrapped("", 16, Style.WHITE)
	_hint.add_theme_constant_override("outline_size", 5)
	_hint.add_theme_color_override("font_outline_color", Color(Style.INK, 0.7))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	add_child(_hint)
	# Bottom-anchored: a hint wrapped to more lines grows upward, on screen.
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	resized.connect(_layout)
	# The corner panels change size with their text; keep them apart.
	top_left.resized.connect(_layout)
	top_center.resized.connect(_layout)
	_layout()


func _layout() -> void:
	var view: Vector2 = size
	_crosshair.position = view * 0.5 - Vector2(12, 12)
	_crosshair.size = Vector2(24, 24)
	_prompt.position = Vector2(view.x * 0.5 - 300, view.y * 0.5 + 22)
	_prompt.size = Vector2(600, 30)
	_hotbar.position = Vector2((view.x - 9 * 82) * 0.5, view.y - 104)
	_selected_name.position = Vector2(view.x * 0.5 - 300, view.y - 140)
	_selected_name.size = Vector2(600, 30)
	_message.position = Vector2(view.x * 0.5 - 500, view.y - 182)
	_message.size = Vector2(1000, 32)
	# Bottom-left, clear of the centred hotbar even in a small window; it grows up.
	_hint.offset_left = 20.0
	_hint.offset_right = 20.0 + minf(520.0, (view.x - 9 * 82) * 0.5 - 40.0)
	_hint.offset_bottom = -14.0
	_hint.offset_top = -14.0
	# The shrine line is centred unless the status panel reaches it (a
	# narrow window); then it takes the top-right corner, prayers below it.
	var status: Control = get_node("StatusPanel")
	var shrine_panel: Control = get_node("ShrinePanel")
	var x: float = view.x * 0.5 - shrine_panel.size.x * 0.5
	var prayers_y: float = 18.0
	if x < status.position.x + status.size.x + 16.0:
		x = view.x - shrine_panel.size.x - 20.0
		prayers_y = 18.0 + shrine_panel.size.y + 10.0
	shrine_panel.position = Vector2(x, 18)
	_prayers.position = Vector2(view.x - 520, prayers_y)
	_prayers.size = Vector2(500, 0)


func _draw_crosshair() -> void:
	var center := Vector2(12, 12)
	var color := Color(1, 1, 1, 0.85)
	_crosshair.draw_line(center - Vector2(9, 0), center - Vector2(3, 0), color, 2.0)
	_crosshair.draw_line(center + Vector2(3, 0), center + Vector2(9, 0), color, 2.0)
	_crosshair.draw_line(center - Vector2(0, 9), center - Vector2(0, 3), color, 2.0)
	_crosshair.draw_line(center + Vector2(0, 3), center + Vector2(0, 9), color, 2.0)


func flash(text: String, bad: bool = false) -> void:
	_message.text = text
	_message.add_theme_color_override("font_color", Style.WARN if bad else Style.WHITE)
	_message_time = 2.6


func _process(delta: float) -> void:
	if _message_time > 0.0:
		_message_time -= delta
		_message.modulate.a = clampf(_message_time / 0.6, 0.0, 1.0)


func _icon(block: int) -> Texture2D:
	var region := AtlasTexture.new()
	region.atlas = _atlas
	var tile: Vector2i = Registry.tiles[block][0]
	var size: float = float(_atlas.get_width()) / Registry.atlas_size.x
	region.region = Rect2(tile.x * size, tile.y * size, size, size)
	return region


## state: clock, stock (resource -> int), hotbar (Array[int]), selected,
## shrine (String), prayers (Array[String]), hint (String), crosshair (bool)
func refresh(state: Dictionary) -> void:
	_set_text(_clock, state.get("clock", ""))
	var stock: Dictionary = state.get("stock", {})
	var parts: Array = []
	for resource in ["wood", "stone", "thatch", "berries", "ore", "soil"]:
		if int(stock.get(resource, 0)) > 0:
			parts.append("%s %d" % [Text.label("resource_" + resource), int(stock[resource])])
	_set_text(_stock, Text.label("hud_stock") + "  " + ("   ".join(parts) if not parts.is_empty() else Text.label("hud_stock_empty")))
	_set_text(_shrine, state.get("shrine", ""))
	get_node("ShrinePanel").visible = not _shrine.text.is_empty()
	_crosshair.visible = state.get("crosshair", true)
	_set_text(_hint, state.get("hint", ""))
	_set_text(_prompt, state.get("prompt", ""))
	_set_text(_guide, state.get("guide", ""))
	_guide.visible = not _guide.text.is_empty()
	_guide_hint.visible = _guide.visible
	if _guide_hint.visible:
		_set_text(_guide_hint, Text.format("prompt_dismiss", {"key": _key_name("dismiss_prompt")}))
	var hotbar: Array = state.get("hotbar", [])
	var selected: int = int(state.get("selected", 0))
	_ensure_slot_styles()
	for slot in range(_slots.size()):
		var box: PanelContainer = _slots[slot]
		var block: int = int(hotbar[slot]) if slot < hotbar.size() else 0
		var icon: TextureRect = _slot_labels[slot]
		if icon.get_meta("block", -1) != block:
			icon.texture = _icon(block) if block != 0 else null
			icon.set_meta("block", block)
		_set_text(_slot_counts[slot], str(int(stock.get(Registry.resource(block), 0))) if block != 0 else "")
		var variant: int = (2 if slot == selected else 0) + (1 if block != 0 else 0)
		if box.get_meta("style", -1) != variant:
			box.add_theme_stylebox_override("panel", _slot_style[variant])
			box.set_meta("style", variant)
	var chosen: int = int(hotbar[selected]) if selected < hotbar.size() else 0
	if chosen != 0:
		_set_text(_selected_name, "%s  ·  %s" % [Text.label("block_" + Registry.block_name(chosen)), Text.label("resource_" + Registry.resource(chosen))])
	else:
		_set_text(_selected_name, Text.label("hotbar_slot_empty"))
	_set_prayers(state.get("prayers", []))
	_hotbar.visible = state.get("hotbar_visible", true)
	_selected_name.visible = _hotbar.visible


## Assigning a label's text re-lays it out even when the text is the same.
static func _set_text(label: Label, text: String) -> void:
	if label.text != text:
		label.text = text


## Four slot looks: empty or filled, plain or selected. Rebuilt only when the
## high-contrast setting changes, since the panel colours depend on it.
func _ensure_slot_styles() -> void:
	if not _slot_style.is_empty() and _slot_style_contrast == Style.high_contrast:
		return
	_slot_style_contrast = Style.high_contrast
	_slot_style.clear()
	for variant in range(4):
		var style: StyleBoxFlat = Style.panel_box(0.7 if variant % 2 == 1 else 0.4, 8, 6)
		if variant >= 2:
			style.border_color = Style.GOLD
			style.set_border_width_all(3)
		_slot_style.append(style)
	for box in _slots:
		box.set_meta("style", -1)


func _set_prayers(lines: Array) -> void:
	if lines == _prayer_keys:
		return
	_prayer_keys = lines.duplicate()
	for child in _prayers.get_children():
		child.queue_free()
	for line in lines:
		var card := Style.panel(0.72)
		var text := Style.wrapped(str(line), 17, Style.FAITH)
		text.custom_minimum_size.x = 460
		card.add_child(text)
		_prayers.add_child(card)


## The first key bound to an action, as the player sees it.
static func _key_name(action: String) -> String:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			return OS.get_keycode_string((event as InputEventKey).physical_keycode)
	return "?"

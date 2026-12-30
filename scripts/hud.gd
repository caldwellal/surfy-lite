extends CanvasLayer
## SurfyLite UI:
## - Title screen: only the game name and one START button.
## - In-run + finish: one compact rectangle on the left, everything scaled down.
## There is no pause menu and no sensitivity control.

signal start_requested
signal restart_requested
signal menu_requested

const PAPER := Color("#fff3df")
const PAPER_DIM := Color("#b8c4c9")
const ORANGE := Color("#ff8c42")
const ORANGE_HOT := Color("#ffb066")
const CYAN := Color("#9fe8ff")
const GREEN := Color("#8fe3b0")
const INK := Color("#071724")
const PANEL_BG := Color(0.027, 0.078, 0.12, 0.86)
const PANEL_BORDER := Color(1.0, 0.95, 0.87, 0.16)

var _body_font: SystemFont
var _strong_font: SystemFont
var _title_font: SystemFont
var _mono_font: SystemFont
var _ui: Control

# Title screen
var _menu_root: Control
var _start_button: Button

# Compact left-side panel (in-run + finish)
var _panel: PanelContainer
var _stats_box: VBoxContainer
var _finish_box: VBoxContainer
var _speed_value: Label
var _timer_value: Label
var _section_summary: Label
var _section_name: Label
var _best_value: Label
var _hint_label: Label
var _finish_time: Label
var _finish_caption: Label
var _finish_best: Label
var _replay_button: Button


func _ready() -> void:
	layer = 20
	_build_fonts()
	_ui = Control.new()
	_ui.name = "Interface"
	add_child(_ui)
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ui_theme := Theme.new()
	ui_theme.default_font = _body_font
	ui_theme.default_font_size = 12
	_ui.theme = ui_theme

	_build_menu()
	_build_panel()
	show_menu()


func _build_fonts() -> void:
	_body_font = SystemFont.new()
	_body_font.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial"])
	_body_font.font_weight = 500
	_strong_font = SystemFont.new()
	_strong_font.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial"])
	_strong_font.font_weight = 700
	_title_font = SystemFont.new()
	_title_font.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Arial"])
	_title_font.font_weight = 800
	_mono_font = SystemFont.new()
	_mono_font.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "Courier New"])
	_mono_font.font_weight = 500


func _full_rect(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _anchor(c: Control, al: float, at: float, ar: float, ab: float, ol: float, ot: float, or_: float, ob: float) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = or_
	c.offset_bottom = ob


func _panel_style(bg: Color, border: Color, radius: int, border_width: int, pad: int, shadow_size: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_width
	sb.border_width_right = border_width
	sb.border_width_top = border_width
	sb.border_width_bottom = border_width
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.20)
	sb.shadow_size = shadow_size
	sb.shadow_offset = Vector2(0, 3)
	return sb


func _label(text: String, size: int, color: Color = PAPER, font: Font = null, uppercase: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.uppercase = uppercase
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font != null:
		l.add_theme_font_override("font", font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(text: String, primary: bool, min_size: Vector2, font_size: int = 13) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", _strong_font)
	b.add_theme_font_size_override("font_size", font_size)

	var normal := StyleBoxFlat.new()
	var hover := StyleBoxFlat.new()
	var pressed := StyleBoxFlat.new()
	var focus := StyleBoxFlat.new()
	for sb in [normal, hover, pressed]:
		sb.corner_radius_top_left = 5
		sb.corner_radius_top_right = 5
		sb.corner_radius_bottom_left = 5
		sb.corner_radius_bottom_right = 5
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.content_margin_top = 7
		sb.content_margin_bottom = 7
	if primary:
		normal.bg_color = ORANGE
		hover.bg_color = ORANGE_HOT
		pressed.bg_color = Color("#dc6f2c")
		b.add_theme_color_override("font_color", INK)
		b.add_theme_color_override("font_hover_color", INK)
		b.add_theme_color_override("font_pressed_color", INK)
		b.add_theme_color_override("font_focus_color", INK)
		focus.border_color = PAPER
	else:
		normal.bg_color = Color(0.04, 0.12, 0.18, 0.85)
		hover.bg_color = Color(0.075, 0.20, 0.28, 0.95)
		pressed.bg_color = Color(0.025, 0.08, 0.13, 0.95)
		for sb in [normal, hover, pressed]:
			sb.border_color = Color(1.0, 0.95, 0.87, 0.28)
			sb.border_width_left = 1
			sb.border_width_right = 1
			sb.border_width_top = 1
			sb.border_width_bottom = 1
		b.add_theme_color_override("font_color", PAPER)
		b.add_theme_color_override("font_hover_color", PAPER)
		b.add_theme_color_override("font_pressed_color", ORANGE_HOT)
		b.add_theme_color_override("font_focus_color", PAPER)
		focus.border_color = ORANGE
	focus.draw_center = false
	focus.border_width_left = 2
	focus.border_width_right = 2
	focus.border_width_top = 2
	focus.border_width_bottom = 2
	focus.corner_radius_top_left = 8
	focus.corner_radius_top_right = 8
	focus.corner_radius_bottom_left = 8
	focus.corner_radius_bottom_right = 8
	focus.expand_margin_left = 2
	focus.expand_margin_right = 2
	focus.expand_margin_top = 2
	focus.expand_margin_bottom = 2

	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", focus)
	return b


func _divider() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(1.0, 0.95, 0.87, 0.14)
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


# ----------------------------------------------------------------------------
# Title screen: name + START only
# ----------------------------------------------------------------------------

func _build_menu() -> void:
	_menu_root = Control.new()
	_menu_root.name = "Title"
	_ui.add_child(_menu_root)
	_full_rect(_menu_root)
	_menu_root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var shade := ColorRect.new()
	shade.color = Color(0.012, 0.035, 0.065, 0.26)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.anchor_right = 0.56
	shade.anchor_bottom = 1.0
	menu_root_add(shade)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_root.add_child(col)
	_anchor(col, 0.0, 0.0, 0.0, 0.0, 64.0, 150.0, 760.0, 460.0)

	var title := _label("SurfyLite", 96, PAPER, _title_font)
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.32))
	title.add_theme_constant_override("shadow_offset_x", 3)
	title.add_theme_constant_override("shadow_offset_y", 5)
	col.add_child(title)

	var accent := ColorRect.new()
	accent.color = ORANGE
	accent.custom_minimum_size = Vector2(72, 5)
	accent.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(accent)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(gap)

	_start_button = _button("START", true, Vector2(220, 52), 16)
	_start_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_start_button.pressed.connect(func() -> void: start_requested.emit())
	col.add_child(_start_button)


func menu_root_add(c: Control) -> void:
	_menu_root.add_child(c)
	_full_rect(c)


# ----------------------------------------------------------------------------
# Single compact left-side panel
# ----------------------------------------------------------------------------

func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.name = "InfoPanel"
	_panel.add_theme_stylebox_override("panel", _panel_style(PANEL_BG, PANEL_BORDER, 6, 1, 11, 8))
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.custom_minimum_size = Vector2(246, 0)
	_ui.add_child(_panel)
	_panel.position = Vector2(16, 16)

	# --- Normal in-run stats -------------------------------------------------
	_stats_box = VBoxContainer.new()
	_stats_box.add_theme_constant_override("separation", 1)
	_stats_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_stats_box)

	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_box.add_child(top_row)
	var brand := _label("SurfyLite", 12, ORANGE_HOT, _strong_font)
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(brand)
	_section_summary = _label("01 / 08", 10, PAPER_DIM, _mono_font)
	top_row.add_child(_section_summary)

	var speed_row := HBoxContainer.new()
	speed_row.add_theme_constant_override("separation", 5)
	speed_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_box.add_child(speed_row)
	_speed_value = _label("000", 28, PAPER, _title_font)
	_speed_value.add_theme_constant_override("line_spacing", -8)
	speed_row.add_child(_speed_value)
	var unit := _label("u/s", 10, PAPER_DIM, _strong_font)
	unit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	unit.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	speed_row.add_child(unit)

	_timer_value = _label("00:00.00", 17, PAPER, _mono_font)
	_stats_box.add_child(_timer_value)
	_section_name = _label("FIRST DROP", 10, ORANGE_HOT, _strong_font, true)
	_stats_box.add_child(_section_name)
	_best_value = _label("BEST  --:--.--", 9, PAPER_DIM, _mono_font)
	_stats_box.add_child(_best_value)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 3)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_box.add_child(gap)
	_stats_box.add_child(_divider())
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 2)
	gap2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_box.add_child(gap2)

	_hint_label = _label("", 11, PAPER, _body_font)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.custom_minimum_size = Vector2(222, 0)
	_stats_box.add_child(_hint_label)

	# --- Finish view, shown in the same rectangle ----------------------------
	_finish_box = VBoxContainer.new()
	_finish_box.add_theme_constant_override("separation", 2)
	_finish_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_finish_box.visible = false
	_panel.add_child(_finish_box)

	var finish_top := HBoxContainer.new()
	finish_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_finish_box.add_child(finish_top)
	var cleared := _label("LINE CLEARED", 10, GREEN, _strong_font, true)
	cleared.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	finish_top.add_child(cleared)
	finish_top.add_child(_label("SurfyLite", 11, ORANGE_HOT, _strong_font))

	_finish_time = _label("00:00.00", 28, PAPER, _title_font)
	_finish_time.add_theme_constant_override("line_spacing", -8)
	_finish_box.add_child(_finish_time)
	_finish_caption = _label("PERSONAL BEST", 9, PAPER_DIM, _strong_font, true)
	_finish_box.add_child(_finish_caption)
	_finish_best = _label("00:00.00", 12, ORANGE_HOT, _strong_font)
	_finish_box.add_child(_finish_best)

	var fgap := Control.new()
	fgap.custom_minimum_size = Vector2(0, 5)
	fgap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_finish_box.add_child(fgap)

	_replay_button = _button("RUN AGAIN", true, Vector2(0, 32), 12)
	_replay_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_replay_button.pressed.connect(func() -> void: restart_requested.emit())
	_finish_box.add_child(_replay_button)
	var menu_btn := _button("MENU", false, Vector2(0, 30), 12)
	menu_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_btn.pressed.connect(func() -> void: menu_requested.emit())
	_finish_box.add_child(menu_btn)


func _resize_panel() -> void:
	if _panel != null:
		_panel.reset_size()


func set_speed(speed: float) -> void:
	if _speed_value != null:
		_speed_value.text = "%03d" % int(round(speed))


func set_time(seconds: float) -> void:
	if _timer_value != null:
		_timer_value.text = format_time(seconds)


func set_section(stage_index: int, stage_total: int, section_name: String) -> void:
	if _section_summary != null:
		_section_summary.text = "%02d / %02d" % [stage_index + 1, stage_total]
		_section_name.text = section_name


func set_best_time(seconds: float) -> void:
	if _best_value != null:
		_best_value.text = "BEST  --:--.--" if seconds <= 0.0 else "BEST  %s" % format_time(seconds)


func show_hint(text: String, accent: Color = PAPER, _duration: float = 0.0) -> void:
	if _hint_label == null:
		return
	_hint_label.text = text
	_hint_label.add_theme_color_override("font_color", accent)
	_resize_panel.call_deferred()


func hide_hint() -> void:
	if _hint_label != null:
		_hint_label.text = ""


func format_time(seconds: float) -> String:
	var safe := maxf(seconds, 0.0)
	var minutes := int(safe) / 60
	var secs := fmod(safe, 60.0)
	return "%02d:%05.2f" % [minutes, secs]


# ----------------------------------------------------------------------------
# Screen switching
# ----------------------------------------------------------------------------

func show_menu() -> void:
	_menu_root.visible = true
	_panel.visible = false
	if _start_button != null:
		_start_button.grab_focus.call_deferred()


func show_playing() -> void:
	_menu_root.visible = false
	_panel.visible = true
	_stats_box.visible = true
	_finish_box.visible = false
	if _hint_label != null:
		_hint_label.text = ""
	_resize_panel.call_deferred()


func show_finish(time_seconds: float, best_seconds: float, new_best: bool) -> void:
	_menu_root.visible = false
	_panel.visible = true
	_stats_box.visible = false
	_finish_box.visible = true
	_finish_time.text = format_time(time_seconds)
	if new_best:
		_finish_caption.text = "NEW PERSONAL BEST"
		_finish_caption.add_theme_color_override("font_color", GREEN)
		_finish_best.text = format_time(best_seconds)
		_finish_best.add_theme_color_override("font_color", GREEN)
	else:
		_finish_caption.text = "PERSONAL BEST"
		_finish_caption.add_theme_color_override("font_color", PAPER_DIM)
		_finish_best.text = format_time(best_seconds)
		_finish_best.add_theme_color_override("font_color", ORANGE_HOT)
	_resize_panel.call_deferred()
	if _replay_button != null:
		_replay_button.grab_focus.call_deferred()

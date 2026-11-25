extends RefCounted
## One palette and a few builders so every screen reads the same, built on the
## toolkit's Palette and UiKit (`Style.ui` for screens that take a kit, such
## as the toolkit's settings page). Sizes are authored at 1080p; the
## canvas_items stretch scales them for smaller windows.
## The look follows docs/design/art_direction.md: warm ink-wash panels ruled with a thin
## line of aged gold, cream text, and jade kept for the sacred.
## Type (docs/design/font_direction.md): a woodblock-flavoured Mincho serif for titles,
## shrine names and headings; a clean humanist sans for body text (the project
## theme default, assets/ui_theme.tres) and, in bold, for numbers and counters.
## Both are OFL, subset to Latin in assets/fonts.

const Palette = preload("res://addons/hatchery/ui/palette.gd")
const UiKit = preload("res://addons/hatchery/ui/ui_kit.gd")

const DISPLAY: Font = preload("res://assets/fonts/ShipporiMinchoB1-Bold.ttf")
const BODY: Font = preload("res://assets/fonts/ZenKakuGothicNew-Medium.ttf")
const UTILITY: Font = preload("res://assets/fonts/ZenKakuGothicNew-Bold.ttf")

const INK := Color("1a1714")
static var PANEL := Color(0.11, 0.1, 0.085, 0.86)
const PANEL_SOLID := Color("1e1b17")
static var BORDER := Color("a08a62")
const LEAF := Color("bccb98")
const GOLD := Color("e2bf7c")
const WHITE := Color("f2ebdc")
const MUTED := Color("b8ad99")
static var WARN := Color("eda57c")
static var BAD := Color("e07a6a")
static var GOOD := Color("a9d39a")
const FAITH := Color("a9e2d2")
## Panels drawn opaque with a brighter border (accessibility, M24).
static var high_contrast: bool = false
## Reduce motion (accessibility): no falling leaves or motes, no sky flashes.
static var reduce_motion: bool = false

## The game's colours, fonts and sizes as a toolkit palette.
static var palette: Palette = _palette()
## The toolkit's widget builders over that palette.
static var ui: UiKit = UiKit.new(palette)


static func _palette() -> Palette:
	var result := Palette.new()
	result.background = INK
	result.panel = Color(PANEL, 1.0)
	result.panel_light = Color("3a302a")
	# The aged-gold rule at the strength it is drawn over a panel.
	result.line = BORDER.lerp(PANEL_SOLID, 0.42)
	result.text = WHITE
	result.muted = MUTED
	result.accent = GOLD
	result.good = GOOD
	result.warn = WARN
	result.bad = BAD
	result.shadow = Color(INK, 0.45)
	result.button_fill = Color("2a2520")
	result.button_primary = Color("4a3a2a")
	result.button_pressed = Color("5c4630")
	result.button_disabled = Color("1e1b18")
	result.body_font = BODY
	result.display_font = DISPLAY
	result.utility_font = UTILITY
	result.body_size = 18
	result.heading_size = 30
	# Squarer corners than a modern card: closer to a mounted print.
	result.radius = 4
	result.panel_radius = 6
	result.margin = 18
	result.control_height = 50
	return result


## The accessibility palette (M24): colour-safe swaps harm and good news
## from red and green to orange and blue; high contrast makes panels opaque
## with a bright border.
static func set_palette(colour_safe: bool, contrast: bool) -> void:
	palette.set_accessibility(colour_safe, contrast)
	WARN = palette.warn
	BAD = palette.bad
	GOOD = palette.good
	high_contrast = contrast
	PANEL = Color(0.06, 0.055, 0.05, 1.0) if contrast else Color(0.11, 0.1, 0.085, 0.86)
	BORDER = Color("f2e2b0") if contrast else Color("a08a62")


static func label(text: String, size: int = 20, color: Color = WHITE) -> Label:
	return ui.label(text, size, color)


## A title, shrine name or section heading, set in the display serif.
static func heading(text: String, size: int = 30, color: Color = GOLD) -> Label:
	return ui.heading(text, size, color)


## Numbers, counters and key labels: the bold sans, steady at small sizes.
static func utility(text: String, size: int = 16, color: Color = WHITE) -> Label:
	return ui.utility(text, size, color)


## A heading inside rich text: the theme sets bold in the display serif, a
## step larger than the body so it holds its own beside the sans.
static func rich_heading(text: String, color: Color = GOLD, size: int = 22) -> String:
	return ui.rich_heading(text, size, color)


static func wrapped(text: String, size: int = 18, color: Color = WHITE) -> Label:
	return ui.wrapped(text, size, color)


static func button(text: String, primary: bool = false, size: int = 21) -> Button:
	return ui.button(text, Callable(), primary, size)


static func panel_box(alpha: float = 0.9, radius: int = 12, margin: int = 18) -> StyleBoxFlat:
	var box: StyleBoxFlat = ui.panel_box(alpha, margin)
	box.set_corner_radius_all(mini(radius, palette.panel_radius))
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.32)
	box.content_margin_top = margin - 4
	box.content_margin_bottom = margin - 4
	return box


static func panel(alpha: float = 0.9) -> PanelContainer:
	var result := PanelContainer.new()
	result.add_theme_stylebox_override("panel", panel_box(alpha))
	return result


static func meter(value: float, maximum: float = 100.0, width: float = 160.0, color: Color = LEAF) -> ProgressBar:
	return ui.meter(value, maximum, width, color)


## Need/mood colour: red when low, gold in the middle, green when content.
static func level_color(value: float) -> Color:
	return palette.level_color(value / 100.0)

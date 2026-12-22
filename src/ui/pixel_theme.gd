class_name PixelTheme
## Thème provisoire de l'interface : police Tiny5 à 8 px et aplats bordés.

const FONT: FontFile = preload("res://assets/fonts/tiny5_regular.woff")
const FONT_SIZE: int = 8


static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font = FONT
	theme.default_font_size = FONT_SIZE
	theme.set_color("font_color", "Label", Pal.PAPER)
	theme.set_constant("line_spacing", "Label", 1)
	theme.set_stylebox("panel", "PanelContainer", box(Pal.PANEL, Pal.INK, 8, 6))
	theme.set_stylebox("normal", "Button", box(Pal.PANEL_LIGHT, Pal.INK, 4, 1))
	theme.set_stylebox("hover", "Button", box(Pal.PANEL_LIGHT.lightened(0.15), Pal.PAPER_DARK, 4, 1))
	theme.set_stylebox("pressed", "Button", box(Pal.INK, Pal.GOLD, 4, 1))
	theme.set_stylebox("hover_pressed", "Button", box(Pal.INK, Pal.GOLD, 4, 1))
	theme.set_stylebox("disabled", "Button", box(Pal.PANEL, Pal.INK, 4, 1))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for state: String in ["font_color", "font_hover_color"]:
		theme.set_color(state, "Button", Pal.PAPER)
	theme.set_color("font_pressed_color", "Button", Pal.GOLD)
	theme.set_color("font_hover_pressed_color", "Button", Pal.GOLD)
	return theme


static func box(fill: Color, border: Color, margin_x: int, margin_y: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = border
	b.set_border_width_all(1)
	b.anti_aliasing = false
	b.content_margin_left = margin_x
	b.content_margin_right = margin_x
	b.content_margin_top = margin_y
	b.content_margin_bottom = margin_y
	return b


static func label(text: String = "", color: Color = Pal.PAPER, size: int = FONT_SIZE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	if size != FONT_SIZE:
		l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	return b


static func icon(sprite_name: String) -> TextureRect:
	var r := TextureRect.new()
	r.texture = Sprites.texture(sprite_name)
	r.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

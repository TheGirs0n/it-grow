extends Control
class_name InfoTooltip

## Рамка подсказки рисуется с сохранением пропорций (stretch_mode KEEP_ASPECT_CENTERED),
## поэтому она заметно уже самого узла. Раньше текст был растянут по ширине узла
## и высотой в одну строку: длинные подсказки вылезали за рамку и обрезались.
## Теперь текст укладывается во внутреннюю область нарисованной рамки и при
## необходимости уменьшает шрифт.

## Отступ текста от краёв нарисованной рамки (доля её размера) — под орнамент
const TEXT_MARGIN_RATIO: Vector2 = Vector2(0.05, 0.18)
const MIN_FONT_SIZE: int = 14

@export var info_text: RichTextLabel
@export var tooltip_timer: Timer

var simple_tween: Tween

var _base_font_size: int = 24

@onready var _frame: TextureRect = $TooltipTexture


func _ready() -> void:
	_base_font_size = info_text.get_theme_font_size(&"normal_font_size")
	# Обрезанный текст с полосой прокрутки хуже, чем чуть меньший шрифт
	info_text.scroll_active = false
	_frame.resized.connect(_layout_text)
	_layout_text()


func _notification(what: int) -> void:
	# Перевод другой длины — заново подбираем размер шрифта
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_fit_text.call_deferred()


## new_text — ключ перевода (или готовый текст). RichTextLabel сам переводит ключ
## и обновит его при смене языка.
func change_text(new_text: String) -> void:
	info_text.text = new_text.strip_edges()
	_fit_text()


func show_tooltip() -> void:
	# FIX: предыдущий tween не убивался → старая анимация продолжала работать в фоне
	if simple_tween:
		simple_tween.kill()

	simple_tween = get_tree().create_tween()
	simple_tween.tween_property(self, "modulate:a", 1.0, 0.3)
	tooltip_timer.start()


func hide_tooltip() -> void:
	if simple_tween:
		simple_tween.kill()

	simple_tween = get_tree().create_tween()
	simple_tween.tween_property(self, "modulate:a", 0.0, 0.3)


func _layout_text() -> void:
	if _frame.texture == null:
		return
	var texture_size: Vector2 = _frame.texture.get_size()
	var area: Vector2 = _frame.size
	var frame_scale: float = minf(area.x / texture_size.x, area.y / texture_size.y)
	var drawn_size: Vector2 = texture_size * frame_scale
	var margin: Vector2 = drawn_size * TEXT_MARGIN_RATIO

	info_text.set_anchors_preset(Control.PRESET_TOP_LEFT)
	info_text.position = (area - drawn_size) * 0.5 + margin
	info_text.size = drawn_size - margin * 2.0
	_fit_text()


func _fit_text() -> void:
	var font_size: int = _base_font_size
	while true:
		info_text.add_theme_font_size_override(&"normal_font_size", font_size)
		if font_size <= MIN_FONT_SIZE or info_text.get_content_height() <= info_text.size.y:
			return
		font_size -= 1

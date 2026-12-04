extends Control
class_name ManualTemplate

## Исправлены:
##   - start_first_page / start_second_page экспортировались, но не применялись → теперь в _ready()
##   - Выход за границы массива при нечётном числе ресурсов:
##     current_second_page += 2 могло дать индекс > size()-1 → заменено на clamp + граничную проверку

const MIN_PAGE_FONT_SIZE: int = 12

@export var plant_description: Array[PlantResource]

@export_group("Book Texture")
@export var book_texture: TextureRect
@export var book_texture_title: CompressedTexture2D
@export var book_texture_open: CompressedTexture2D

@export_group("Texts")
@export var first_text: RichTextLabel
@export var second_text: RichTextLabel

@export_group("Start Pages")
@export var start_first_page: int = 0
@export var start_second_page: int = 1

@export_group("Change Page Buttons")
@export var prev_page_button: Button
@export var next_page_button: Button

var current_first_page: int = 0
var current_second_page: int = 1
var is_book_on_title: bool = false
var _has_second_page: bool = true
# Размер шрифта страниц из сцены: от него уменьшаем, если текст не влезает
var _base_font_sizes: Dictionary[RichTextLabel, int] = {}

@onready var _close_button: Button = get_node_or_null("CloseBook") as Button


func _ready() -> void:
	# FIX: применяем экспортируемые стартовые страницы
	current_first_page = start_first_page
	current_second_page = start_second_page
	if current_second_page >= plant_description.size():
		_set_spread(current_first_page)
	for label: RichTextLabel in [first_text, second_text]:
		_base_font_sizes[label] = label.get_theme_font_size(&"normal_font_size")
	# Стрелки листания и закрытие книги — плоские кнопки без текстуры наведения
	for button: Button in [prev_page_button, next_page_button, _close_button]:
		if button != null:
			button.mouse_entered.connect(func() -> void: HoverHighlight.set_highlighted(button, true))
			button.mouse_exited.connect(func() -> void: HoverHighlight.set_highlighted(button, false))


func _notification(what: int) -> void:
	# Перевод другой длины — заново подбираем размер шрифта страниц
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_fit_pages.call_deferred()


func open_start() -> void:
	open_book_title()
	change_text(current_first_page, current_second_page)


func _on_prev_pressed() -> void:
	if current_first_page > 0:
		_set_spread(current_first_page - 2)

	GlobalAudio.play_page_prev()
	change_text(current_first_page, current_second_page)


func _on_next_pressed() -> void:
	# Листаем, только если на следующем развороте есть хотя бы одна страница
	if current_first_page + 2 < plant_description.size():
		_set_spread(current_first_page + 2)

	GlobalAudio.play_page_next()
	change_text(current_first_page, current_second_page)


## Разворот всегда «левая + следующая за ней». Раньше при листании назад с последнего
## нечётного разворота (8, 8) вторая страница уезжала на (6, 6) и пары сбивались.
func _set_spread(first_page: int) -> void:
	current_first_page = first_page
	current_second_page = mini(first_page + 1, plant_description.size() - 1)


func change_text(new_first_page_id: int, new_second_page_id: int) -> void:
	_fill_pages(new_first_page_id, new_second_page_id)


## Заполняет развороты книги. Текст страницы — ключ перевода из ресурса растения;
## RichTextLabel переводит его сам. Наследники меняют только _get_page_key().
func _fill_pages(new_first_page_id: int, new_second_page_id: int) -> void:
	first_text.text = _get_page_key(plant_description[new_first_page_id])

	# Вторую страницу не показываем на нечётном конце и для растений без описания
	_has_second_page = false
	if new_first_page_id != new_second_page_id:
		var second_key: String = _get_page_key(plant_description[new_second_page_id])
		second_text.text = second_key
		_has_second_page = not second_key.is_empty()

	_fit_pages()
	_update_page_visibility()


func _get_page_key(resource: PlantResource) -> String:
	return resource.plant_description.strip_edges()


func _fit_pages() -> void:
	_fit_to_page(first_text)
	if _has_second_page:
		_fit_to_page(second_text)


## Длинные описания (особенно в переводе) не влезали в страницу, а прокрутить
## их нельзя: метки страниц пропускают мышь к книге. Уменьшаем шрифт, пока текст не влезет.
func _fit_to_page(label: RichTextLabel) -> void:
	var font_size: int = _base_font_sizes.get(label, label.get_theme_font_size(&"normal_font_size"))
	while true:
		label.add_theme_font_size_override(&"normal_font_size", font_size)
		label.add_theme_font_size_override(&"bold_font_size", font_size)
		if font_size <= MIN_PAGE_FONT_SIZE or label.get_content_height() <= label.size.y:
			return
		font_size -= 1


## Тексты и кнопки видны только на раскрытой книге. Раньше _fill_pages() показывал
## вторую страницу безусловно, и она проступала поверх обложки.
func _update_page_visibility() -> void:
	var is_open: bool = not is_book_on_title
	first_text.visible = is_open
	second_text.visible = is_open and _has_second_page
	prev_page_button.visible = is_open
	next_page_button.visible = is_open


func _on_close_pressed() -> void:
	GlobalAudio.play_book_close()
	hide()


func _on_background_texture_gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	if not (event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT):
		return
	if not event.is_pressed():
		return

	if is_book_on_title:
		open_book_page()
	else:
		_on_close_pressed()


func open_book_title() -> void:
	is_book_on_title = true
	book_texture.texture = book_texture_title
	_update_page_visibility()


func open_book_page() -> void:
	is_book_on_title = false
	book_texture.texture = book_texture_open
	_update_page_visibility()

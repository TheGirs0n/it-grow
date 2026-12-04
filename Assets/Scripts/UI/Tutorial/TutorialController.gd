extends CanvasLayer
class_name TutorialController

## Интерактивное обучение поверх первого цветка.
##
## Шаги:
##   INTRO        — вступление, кнопка «Далее»;
##   INVESTIGATE  — осмотр цветка любым инструментом поиска (ждём EventBus.plant_inspected);
##   TOOLS_TIP    — что показывает каждый способ осмотра (лупа, нож, нос, мозг), кнопка «Далее»;
##   BOOKS_TIP    — зачем нужны атлас и дневник бабушки, кнопка «Далее»;
##   CARE         — уход по реальной последовательности цветка (EventBus.plant_care_stage_completed);
##   OUTRO        — финал, кнопка «Далее» → управление возвращается обычной игре.
##
## Контроллер не трогает игровую логику: только слушает сигналы EventBus и ограничивает
## ввод уже имеющимися механизмами (input_pickable, блокировка ручки ящика).
## Шаги переключаются обработчиками сигналов, а не await: при «Пропустить» узел удаляется,
## и подключения к EventBus снимаются вместе с ним — висящих корутин не остаётся.
## Тексты — ключи из Localization.csv: RichTextLabel и кнопки переводят их сами,
## поэтому смена языка в паузе сразу меняет и текст обучения.
## Пока открыта книга, обучение прячется, чтобы не закрывать её страницы.

enum Step { NONE, INTRO, INVESTIGATE, TOOLS_TIP, BOOKS_TIP, CARE, OUTRO }

const BUBBLE_TEX_PATH: String = "res://Assets/Sprites/UI/Tooltip/подложка под текст.png"
const ARROW_TEX_PATH: String = "res://Assets/Sprites/UI/Menus/Pause/стрелочка.png"
const BUTTON_NORMAL_TEX_PATH: String = "res://Assets/Sprites/UI/Buttons/MenuButton/меню_покой.png"
const BUTTON_PRESSED_TEX_PATH: String = "res://Assets/Sprites/UI/Buttons/MenuButton/меню_нажата.png"
const BUTTON_HOVER_TEX_PATH: String = "res://Assets/Sprites/UI/Buttons/MenuButton/меню_наведение.png"
const TEXT_FONT_PATH: String = "res://Assets/Fonts/ofont.ru_Daneehand.ttf"
const BUTTON_FONT_PATH: String = "res://Assets/Fonts/ofont.ru_Gnocchi.ttf"

## Панель подсказки — в правом верхнем углу: не закрывает счётчик дня, попытки,
## ящики с инструментами слева и цветок в центре.
## PANEL_SIZE — минимальный размер: длинный текст растягивает панель вниз.
const PANEL_SIZE: Vector2 = Vector2(500.0, 150.0)
const PANEL_MARGIN: Vector2 = Vector2(16.0, 104.0)
## Рамка из текстуры подсказки рисуется как 9-patch в уменьшенном масштабе:
## уголки и завитки не растягиваются, а сама рамка не выглядит огромной.
const FRAME_SCALE: float = 0.3
const FRAME_PATCH_MARGIN_X: int = 200
const FRAME_PATCH_MARGIN_Y: int = 110
const TEXT_FONT_SIZE: int = 20
const TEXT_COLOR: Color = Color(0.17, 0.15, 0.14)
const TEXT_PADDING: Vector2 = Vector2(42.0, 20.0)
## Зазор между текстом и строкой с кнопкой «Далее»
const TEXT_BUTTON_GAP: float = 8.0

const NEXT_BUTTON_SIZE: Vector2 = Vector2(112.0, 48.0)
const SKIP_BUTTON_SIZE: Vector2 = Vector2(200.0, 85.0)
const BUTTON_FONT_SIZE: int = 15
const SKIP_FONT_SIZE: int = 12
const SCREEN_MARGIN: float = 16.0

## Стрелка: исходная текстура 135×259 и смотрит вправо — уменьшаем и поворачиваем вниз.
const ARROW_SIZE: Vector2 = Vector2(34.0, 66.0)
## Исходная стрелка тёмная и теряется на тёмном ящике — перекрашиваем шейдером:
## заливка светлая, контур тёмный (контур в текстуре почти чёрный, заливка — тёмно-серая).
const ARROW_SHADER_CODE: String = """
shader_type canvas_item;
uniform vec4 fill_color : source_color = vec4(0.98, 0.93, 0.78, 1.0);
uniform vec4 outline_color : source_color = vec4(0.17, 0.12, 0.09, 1.0);
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float luminance = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	float fill = smoothstep(0.08, 0.16, luminance);
	COLOR = vec4(mix(outline_color.rgb, fill_color.rgb, fill), tex.a * COLOR.a);
}
"""
const ARROW_GAP: float = 6.0
const ARROW_BOB_HEIGHT: float = 8.0
const ARROW_BOB_SPEED: float = 3.0

const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.2)
const LAYER_ABOVE_GAME: int = 128

var _main_ui: MainUI
var _plant: PlantTemplate

var _step: Step = Step.NONE
var _care_sequence: Array[GlobalEnums.PLANT_CARE_TYPE] = []
var _care_index: int = 0
var _finished: bool = false

var _root: Control
var _panel: Control
var _label: RichTextLabel
var _next_button: TextureButton
var _skip_button: TextureButton
var _frame: NinePatchRect
var _arrow: TextureRect
var _arrow_enabled: bool = false
var _arrow_time: float = 0.0


func begin(main_ui: MainUI) -> void:
	_main_ui = main_ui
	_plant = main_ui.plant_spawn_location.get_current_plant()

	# Без растения вести обучение не по чему — мягко выходим и не блокируем игру
	if _plant == null:
		push_warning("TutorialController: растение не найдено, обучение пропущено")
		_finish()
		return

	_care_sequence = _plant.plant_care_stages.duplicate()
	_build_ui()
	_wire_events()
	_enter_step(Step.INTRO)


func _process(delta: float) -> void:
	if _root == null:
		return
	_root.visible = not _is_manual_open()
	if not _arrow_enabled:
		return
	var target: Rect2 = _get_arrow_target()
	# Цель может пропасть (цветок закрыт кругом осмотра) — тогда стрелку прячем
	_arrow.visible = target.size != Vector2.ZERO
	if not _arrow.visible:
		return
	_arrow_time += delta
	var bob: float = (sin(_arrow_time * ARROW_BOB_SPEED * TAU * 0.5) + 1.0) * 0.5 * ARROW_BOB_HEIGHT
	# После поворота на 90° видимая ширина стрелки — ARROW_SIZE.y, высота — ARROW_SIZE.x
	var tip: Vector2 = Vector2(target.get_center().x, target.position.y - ARROW_GAP - bob)
	_arrow.position = tip - Vector2(ARROW_SIZE.x * 0.5, ARROW_SIZE.y * 0.5) - Vector2(0.0, ARROW_SIZE.x * 0.5)


# --- Сигналы ---

func _wire_events() -> void:
	# Подписки на методы этого узла снимаются автоматически, когда обучение удаляется
	EventBus.plant_inspected.connect(_on_plant_inspected)
	EventBus.plant_care_stage_completed.connect(_on_plant_care_stage_completed)
	EventBus.game_paused.connect(_on_game_paused)
	EventBus.game_continued.connect(_on_game_continued)


func _on_plant_inspected() -> void:
	if _step == Step.INVESTIGATE:
		_enter_step(Step.TOOLS_TIP)


func _on_plant_care_stage_completed() -> void:
	if _step != Step.CARE:
		return
	_care_index += 1
	if _care_index >= _care_sequence.size():
		_enter_step(Step.OUTRO)
	else:
		_show_care_step()


## Пауза рисуется в MainUI под оверлеем — прячем обучение, чтобы не закрывать меню паузы
func _on_game_paused() -> void:
	visible = false


func _on_game_continued() -> void:
	visible = true


func _on_next_pressed() -> void:
	GlobalAudio.play_page_next()
	match _step:
		Step.INTRO:
			_enter_step(Step.INVESTIGATE)
		Step.TOOLS_TIP:
			_enter_step(Step.BOOKS_TIP)
		Step.BOOKS_TIP:
			_enter_step(Step.CARE)
		Step.OUTRO:
			_finish()


func _on_skip_pressed() -> void:
	_finish()


func _on_button_hovered() -> void:
	if not GlobalAudio.button_hovered.playing:
		GlobalAudio.play_button_hover()


# --- Шаги ---

func _enter_step(step: Step) -> void:
	_step = step
	match step:
		Step.INTRO:
			# Пока игрок читает вступление, инструменты ухода не должны тратить попытки
			_main_ui.care_box_ui.disable_input_for_items()
			_show_text("TUTORIAL_INTRO", true, false)
		Step.INVESTIGATE:
			_main_ui.care_box_ui.disable_input_for_items()
			_show_text("TUTORIAL_INVESTIGATE", false, true)
		Step.TOOLS_TIP:
			# Стрелка на цветок: нос и мозг появляются по клику на сам цветок
			_show_text("TUTORIAL_TOOLS_TIP", true, true)
		Step.BOOKS_TIP:
			_show_text("TUTORIAL_BOOKS_TIP", true, true)
		Step.CARE:
			# Закрываем и запираем ящик, чтобы игрок не отключил инструменты ухода, открыв его
			_main_ui.find_box_ui.close_box()
			_main_ui.find_box_ui.set_handle_enabled(false)
			_care_index = 0
			if _care_sequence.is_empty():
				_enter_step(Step.OUTRO)
				return
			_show_care_step()
		Step.OUTRO:
			_restore_game_input()
			_show_text("TUTORIAL_OUTRO", true, false)


func _show_care_step() -> void:
	var care_type: GlobalEnums.PLANT_CARE_TYPE = _care_sequence[_care_index]
	_main_ui.care_box_ui.set_only_enabled(care_type)
	_show_text(_care_text_key(care_type), false, true)


func _show_text(key: String, with_next_button: bool, with_arrow: bool) -> void:
	_label.text = key
	_next_button.visible = with_next_button
	_arrow_enabled = with_arrow
	# Видимость стрелки выставит _process, когда найдётся её цель
	_arrow.visible = false
	_arrow_time = 0.0
	_layout_panel()


## Куда смотрит стрелка сейчас: ведём игрока по цепочке «инструмент → цветок»
func _get_arrow_target() -> Rect2:
	match _step:
		Step.INVESTIGATE:
			var find_box: FindBoxUI = _main_ui.find_box_ui
			if find_box.current_find_box_item != null:
				return _plant_rect()
			if find_box.is_open:
				return _control_rect(find_box.get_magnifier())
			return _control_rect(find_box.get_handle())
		Step.TOOLS_TIP:
			# Круг с носом и мозгом уже открыт — на цветок больше показывать незачем
			if _main_ui.find_box_circle_center_add.visible:
				return Rect2()
			return _plant_rect()
		Step.BOOKS_TIP:
			var find_box: FindBoxUI = _main_ui.find_box_ui
			if not find_box.is_open:
				return _control_rect(find_box.get_handle())
			# Одна стрелка на обе книги: они стоят рядом в ящике
			return _control_rect(find_box.get_care_book()).merge(_control_rect(find_box.get_find_book()))
		Step.CARE:
			var care_box: CareBoxUI = _main_ui.care_box_ui
			if care_box.current_care_box_item != null:
				return _plant_rect()
			var item: CareBoxItem = care_box.get_item(_care_sequence[_care_index])
			if item != null:
				return _sprite_rect(item.sprite)
	return Rect2()


func _care_text_key(care_type: GlobalEnums.PLANT_CARE_TYPE) -> String:
	match care_type:
		GlobalEnums.PLANT_CARE_TYPE.WATERING_CAN:
			return "TUTORIAL_CARE_WATERING"
		GlobalEnums.PLANT_CARE_TYPE.RAKE:
			return "TUTORIAL_CARE_RAKE"
		GlobalEnums.PLANT_CARE_TYPE.FERTILIZER:
			return "TUTORIAL_CARE_FERTILIZER"
	return ""


func _is_manual_open() -> bool:
	return _main_ui.care_manual.visible or _main_ui.find_manual.visible


# --- Завершение ---

func _restore_game_input() -> void:
	_main_ui.find_box_ui.set_handle_enabled(true)
	if _main_ui.find_box_ui.is_open:
		# Открытый ящик сам держит инструменты ухода выключенными
		_main_ui.care_box_ui.disable_input_for_items()
	else:
		_main_ui.care_box_ui.enable_input_for_items()


func _finish() -> void:
	if _finished:
		return
	_finished = true
	_step = Step.NONE

	if _main_ui != null:
		_restore_game_input()
	SettingManager.set_tutorial_completed(true)
	EventBus.tutorial_finished.emit()
	queue_free()


# --- Геометрия целей (экранные координаты) ---

func _control_rect(control: Control) -> Rect2:
	if control == null:
		return Rect2()
	return control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)


func _sprite_rect(sprite: Sprite2D) -> Rect2:
	if sprite == null or sprite.texture == null:
		return Rect2()
	return sprite.get_global_transform_with_canvas() * sprite.get_rect()


func _plant_rect() -> Rect2:
	if not is_instance_valid(_plant):
		return Rect2()
	return _sprite_rect(_plant.plant_texture)


# --- Построение оверлея ---

func _build_ui() -> void:
	layer = LAYER_ABOVE_GAME

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	# IGNORE — клики проходят сквозь оверлей к инструментам и цветку
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var dim: ColorRect = ColorRect.new()
	dim.color = DIM_COLOR
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	_build_arrow()
	_build_panel()
	_build_skip_button()


func _build_arrow() -> void:
	_arrow = TextureRect.new()
	_arrow.texture = load(ARROW_TEX_PATH) as Texture2D
	_arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_arrow.size = ARROW_SIZE
	_arrow.pivot_offset = ARROW_SIZE * 0.5
	_arrow.rotation = PI * 0.5
	var shader: Shader = Shader.new()
	shader.code = ARROW_SHADER_CODE
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	_arrow.material = material
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.visible = false
	_root.add_child(_arrow)


func _build_panel() -> void:
	_panel = Control.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -PANEL_MARGIN.x - PANEL_SIZE.x
	_panel.offset_right = -PANEL_MARGIN.x
	_panel.offset_top = PANEL_MARGIN.y
	_panel.offset_bottom = PANEL_MARGIN.y + PANEL_SIZE.y
	_root.add_child(_panel)

	_frame = NinePatchRect.new()
	_frame.texture = load(BUBBLE_TEX_PATH) as Texture2D
	_frame.patch_margin_left = FRAME_PATCH_MARGIN_X
	_frame.patch_margin_right = FRAME_PATCH_MARGIN_X
	_frame.patch_margin_top = FRAME_PATCH_MARGIN_Y
	_frame.patch_margin_bottom = FRAME_PATCH_MARGIN_Y
	_frame.scale = Vector2(FRAME_SCALE, FRAME_SCALE)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_frame)

	_label = RichTextLabel.new()
	_label.bbcode_enabled = true
	_label.scroll_active = false
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.position = TEXT_PADDING
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_override("normal_font", load(TEXT_FONT_PATH) as Font)
	_label.add_theme_font_size_override("normal_font_size", TEXT_FONT_SIZE)
	_label.add_theme_color_override("default_color", TEXT_COLOR)
	_panel.add_child(_label)

	_next_button = _make_button("TUTORIAL_NEXT", NEXT_BUTTON_SIZE, BUTTON_FONT_SIZE)
	_next_button.pressed.connect(_on_next_pressed)
	_panel.add_child(_next_button)
	_layout_panel()


func _notification(what: int) -> void:
	# Перевод другой длины — пересчитываем высоту панели (RichTextLabel переводит текст сам)
	if what == NOTIFICATION_TRANSLATION_CHANGED and _label != null:
		_layout_panel.call_deferred()


## Подгоняет высоту панели под текст: короткие подсказки — компактная панель,
## длинные (например, про все инструменты) растягивают её вниз, а не обрезаются.
func _layout_panel() -> void:
	var text_width: float = PANEL_SIZE.x - TEXT_PADDING.x * 2.0
	# Под кнопку «Далее» резервируем строку снизу, без неё — обычный отступ
	var bottom_space: float = TEXT_PADDING.y
	if _next_button.visible:
		bottom_space = NEXT_BUTTON_SIZE.y + TEXT_BUTTON_GAP
	var min_text_height: float = PANEL_SIZE.y - TEXT_PADDING.y - bottom_space

	_label.size = Vector2(text_width, min_text_height)
	var text_height: float = maxf(min_text_height, _label.get_content_height())
	var panel_height: float = TEXT_PADDING.y + text_height + bottom_space

	_label.size = Vector2(text_width, text_height)
	_panel.offset_bottom = _panel.offset_top + panel_height
	_frame.size = Vector2(PANEL_SIZE.x, panel_height) / FRAME_SCALE
	_next_button.position = Vector2(PANEL_SIZE.x, panel_height) - NEXT_BUTTON_SIZE - Vector2(TEXT_PADDING.x, 12.0)


func _build_skip_button() -> void:
	_skip_button = _make_button("TUTORIAL_SKIP", SKIP_BUTTON_SIZE, SKIP_FONT_SIZE)
	_skip_button.anchor_left = 1.0
	_skip_button.anchor_right = 1.0
	_skip_button.anchor_top = 1.0
	_skip_button.anchor_bottom = 1.0
	_skip_button.offset_left = -SCREEN_MARGIN - SKIP_BUTTON_SIZE.x
	_skip_button.offset_right = -SCREEN_MARGIN
	_skip_button.offset_top = -SCREEN_MARGIN - SKIP_BUTTON_SIZE.y
	_skip_button.offset_bottom = -SCREEN_MARGIN
	_skip_button.pressed.connect(_on_skip_pressed)
	_root.add_child(_skip_button)


## Кнопка в стиле меню игры: текстуры «покой/нажата/наведение» и подпись-ключ перевода
func _make_button(text_key: String, button_size: Vector2, font_size: int) -> TextureButton:
	var button: TextureButton = TextureButton.new()
	button.texture_normal = load(BUTTON_NORMAL_TEX_PATH) as Texture2D
	button.texture_pressed = load(BUTTON_PRESSED_TEX_PATH) as Texture2D
	button.texture_hover = load(BUTTON_HOVER_TEX_PATH) as Texture2D
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.size = button_size
	button.mouse_entered.connect(_on_button_hovered)

	var caption: Label = Label.new()
	caption.text = text_key
	caption.set_anchors_preset(Control.PRESET_FULL_RECT)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_override("font", load(BUTTON_FONT_PATH) as Font)
	caption.add_theme_font_size_override("font_size", font_size)
	button.add_child(caption)
	return button

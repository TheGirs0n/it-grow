class_name HoverHighlight
extends RefCounted

## Подсветка интерактивных предметов при наведении (свечение по контуру).
## Вызывается из обработчиков mouse_entered / mouse_exited предметов:
##     HoverHighlight.set_highlighted(sprite, true)
## Материал создаётся при первом наведении, своё значение у каждого предмета.

const SHADER: Shader = preload("res://Assets/Sprites/Shaders/HoverHighlight.gdshader")
## Толщина свечения на экране, в пикселях базового разрешения
const GLOW_SCREEN_PX: float = 7.0
const FADE_TIME: float = 0.15

const _TWEEN_META: StringName = &"_hover_highlight_tween"


static func set_highlighted(visual: CanvasItem, is_highlighted: bool) -> void:
	if visual == null or not visual.is_inside_tree():
		return
	var material: ShaderMaterial = _get_or_create_material(visual)
	if material == null:
		return

	if visual.has_meta(_TWEEN_META):
		var old_tween: Tween = visual.get_meta(_TWEEN_META) as Tween
		if old_tween != null and old_tween.is_valid():
			old_tween.kill()

	if is_highlighted:
		# Масштаб мог поменяться (раскладка, анимация) — пересчитываем толщину
		material.set_shader_parameter(&"glow_width", GLOW_SCREEN_PX / _texture_to_screen_scale(visual))

	var tween: Tween = visual.create_tween()
	tween.tween_property(material, "shader_parameter/highlight", 1.0 if is_highlighted else 0.0, FADE_TIME)
	visual.set_meta(_TWEEN_META, tween)


static func _get_or_create_material(visual: CanvasItem) -> ShaderMaterial:
	var current: ShaderMaterial = visual.material as ShaderMaterial
	if current != null and current.shader == SHADER:
		return current
	if visual.material != null:
		# Чужой материал не перетираем
		return null
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = SHADER
	# Без явного значения свойство shader_parameter/highlight не существует и твин его не находит
	material.set_shader_parameter(&"highlight", 0.0)
	visual.material = material
	return material


## Сколько экранных пикселей приходится на один пиксель текстуры
static func _texture_to_screen_scale(visual: CanvasItem) -> float:
	var canvas_scale: Vector2 = visual.get_global_transform_with_canvas().get_scale().abs()
	var draw_scale: float = 1.0

	var texture_rect: TextureRect = visual as TextureRect
	var is_native_size: bool = texture_rect != null and texture_rect.stretch_mode in [
		TextureRect.STRETCH_KEEP, TextureRect.STRETCH_KEEP_CENTERED, TextureRect.STRETCH_TILE]
	if texture_rect != null and texture_rect.texture != null and not is_native_size:
		var texture_size: Vector2 = texture_rect.texture.get_size()
		var rect_size: Vector2 = texture_rect.size
		if texture_size.x > 0.0 and texture_size.y > 0.0:
			draw_scale = minf(rect_size.x / texture_size.x, rect_size.y / texture_size.y)

	var button: Button = visual as Button
	if button != null and button.expand_icon and button.icon != null:
		var icon_size: Vector2 = button.icon.get_size()
		if icon_size.x > 0.0 and icon_size.y > 0.0:
			draw_scale = minf(button.size.x / icon_size.x, button.size.y / icon_size.y)

	var scale: float = minf(canvas_scale.x, canvas_scale.y) * draw_scale
	return maxf(scale, 0.001)

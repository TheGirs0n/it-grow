extends ManualTemplate
class_name CareManual

## Дневник бабушки: страницы — описание ухода (plant_description).
## Логика разворотов и проверка границ — в ManualTemplate._fill_pages().


func _get_page_key(resource: PlantResource) -> String:
	return resource.plant_description.strip_edges()

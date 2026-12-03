extends ManualTemplate
class_name FindManual

## Атлас растений: страницы — научное описание (plant_cool_description).
## Логика разворотов и проверка границ — в ManualTemplate._fill_pages().


func _get_page_key(resource: PlantResource) -> String:
	return resource.plant_cool_description.strip_edges()

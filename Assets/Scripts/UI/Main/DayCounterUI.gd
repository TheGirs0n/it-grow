extends Control
class_name DayCounterUI

@export_group("Texts")
@export var day_counter_text: RichTextLabel
@export var day_counter_number: RichTextLabel

var _current_day: int = 1


func _notification(what: int) -> void:
	# Язык сменили в настройках во время игры — перерисовываем подпись дня сразу,
	# а не на следующий день (время и так обновляется каждый кадр)
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		set_day_counter_text(_current_day)


func set_day_counter_text(current_day: int) -> void:
	_current_day = current_day
	# Пробел-разделитель ставим здесь: пробелы в конце строк CSV легко теряются
	day_counter_text.text = "%s %d" % [tr("UI_DAY_TIMER_UPPER_TEXT"), current_day]


func set_day_counter_number(current_number: float) -> void:
	# FIX: параметр был int, но EventBus.day_timer_tick эмитит float (time_left таймера)
	# ceili() округляем вверх чтобы таймер не показывал 0 пока идёт последняя секунда
	day_counter_number.text = "%s %d" % [tr("UI_DAY_TIMER_BOTTOM_TEXT"), ceili(current_number)]

extends Control
class_name MainMenuUI

@export_group("Packed Scenes")
@export var settings_scene: PackedScene

@export_group("Buttons")
@export var exit_button: TextureButton

@onready var _menu_buttons: Control = $VBoxContainer


func _ready() -> void:
	if OS.get_name() == "Web":
		exit_button.hide()
	# И при запуске, и при выходе из игры в меню: игровая тема сменяется музыкой меню
	GlobalAudio.play_menu_theme()


func button_hovered() -> void:
	if not GlobalAudio.button_hovered.playing:
		GlobalAudio.play_button_hover()


func _on_start_game_pressed() -> void:
	# FIX: убран GlobalContext.game_manager_instance → EventBus
	# Если GameManager существует в дереве, он сам отреагирует на сигнал и удалится
	EventBus.game_manager_free_requested.emit()

	var start_game : Tutorial = ResourceLoader.load("res://Assets/Scenes/UI/Tutorial.tscn").instantiate()
	get_tree().root.add_child(start_game)
	queue_free()


func _on_settings_pressed() -> void:
	var scene := settings_scene.instantiate() as SettingsUI
	add_child(scene)
	# Кнопки меню просвечивали сквозь полупрозрачную панель настроек и путались с её кнопками
	_menu_buttons.hide()
	scene.tree_exited.connect(_menu_buttons.show)


func _on_exit_pressed() -> void:
	get_tree().quit()

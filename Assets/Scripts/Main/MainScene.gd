extends Node
class_name MainScene

## Composition Root — единственное место, знающее обо всех узлах.
## Удалён GlobalContext; GameManager и MainUI связываются здесь.
##
## Выход в меню (пауза, победа, поражение) шлёт EventBus.game_manager_free_requested.
## Раньше по нему удалялся только GameManager, а MainUI (CanvasLayer поверх меню),
## таймер и растения оставались в дереве — удаляем всю игровую сцену целиком.

const TutorialControllerScene := preload("res://Assets/Scripts/UI/Tutorial/TutorialController.gd")

@export var game_manager: GameManager
@export var main_ui: MainUI


func _ready() -> void:
	EventBus.game_manager_free_requested.connect(_on_game_exit_requested)

	# Обучение показывается только при первом запуске (флаг хранится в settings.cfg)
	var run_tutorial: bool = not SettingManager.is_tutorial_completed()
	game_manager.tutorial_mode = run_tutorial

	main_ui.setup(game_manager)
	# setup() запускает first_entry() → спавнит первое растение
	game_manager.setup(main_ui)

	if run_tutorial:
		_start_tutorial()


func _start_tutorial() -> void:
	var tutorial := TutorialControllerScene.new()
	add_child(tutorial)
	tutorial.begin(main_ui)


func _on_game_exit_requested() -> void:
	# Выход из меню паузы оставлял дерево на паузе, а курсор — в виде инструмента
	get_tree().paused = false
	Input.set_custom_mouse_cursor(null)
	queue_free()

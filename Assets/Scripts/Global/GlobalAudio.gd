extends Node

## Длительность плавной смены фоновой музыки (меню ↔ игра)
const MUSIC_FADE_TIME: float = 1.5

@onready var bag: AudioStreamPlayer = $Bag
@onready var book_close: AudioStreamPlayer = $BookClose
@onready var book_open: AudioStreamPlayer = $BookOpen
@onready var page_next: AudioStreamPlayer = $PageNext
@onready var page_prev: AudioStreamPlayer = $PagePrev
@onready var leafs: AudioStreamPlayer = $Leafs
@onready var knife: AudioStreamPlayer = $Knife
@onready var lose: AudioStreamPlayer = $Lose
@onready var magnifier_use: AudioStreamPlayer = $MagnifierUse
@onready var magnifier_take: AudioStreamPlayer = $MagnifierTake
@onready var new_plants: AudioStreamPlayer = $NewPlants
@onready var plants_grow: AudioStreamPlayer = $PlantsGrow
@onready var rake_take: AudioStreamPlayer = $RakeTake
@onready var rake_use: AudioStreamPlayer = $RakeUse
@onready var watering_can_use: AudioStreamPlayer = $WateringCanUse
@onready var watering_can_take: AudioStreamPlayer = $WateringCanTake
@onready var win: AudioStreamPlayer = $Win
@onready var main_theme: AudioStreamPlayer = $MainTheme
@onready var button_hovered: AudioStreamPlayer = $ButtonHovered
@onready var menu_theme: AudioStreamPlayer = $MenuTheme
## Фон оранжереи (ветер, листья, птицы) — тихо звучит под основной темой в игре
@onready var ambience: AudioStreamPlayer = $Ambience

var _fade_tweens: Dictionary[AudioStreamPlayer, Tween] = {}
## Громкость из сцены: к ней возвращается плавное появление
var _base_volumes: Dictionary[AudioStreamPlayer, float] = {}


func _ready() -> void:
	for player: AudioStreamPlayer in [main_theme, menu_theme, ambience]:
		_base_volumes[player] = player.volume_linear


## Музыка главного меню; игровая тема и фон оранжереи затихают
func play_menu_theme() -> void:
	_fade_out(main_theme)
	_fade_out(ambience)
	_fade_in(menu_theme, false)


## Игровая тема (с начала) и фон оранжереи под ней; музыка меню затихает
func play_main_theme() -> void:
	_fade_out(menu_theme)
	_fade_in(main_theme, true)
	_fade_in(ambience, false)


func _fade_in(player: AudioStreamPlayer, restart: bool) -> void:
	var tween: Tween = _restart_fade(player)
	if restart or not player.playing:
		player.volume_linear = 0.0
		player.play()
	tween.tween_property(player, "volume_linear", _base_volumes[player], MUSIC_FADE_TIME)


func _fade_out(player: AudioStreamPlayer) -> void:
	if not player.playing:
		return
	var tween: Tween = _restart_fade(player)
	tween.tween_property(player, "volume_linear", 0.0, MUSIC_FADE_TIME)
	tween.tween_callback(player.stop)


## Новый переход отменяет недоигранный: иначе старый твин мог бы остановить
## дорожку, которую только что снова включили
func _restart_fade(player: AudioStreamPlayer) -> Tween:
	var old_tween: Tween = _fade_tweens.get(player) as Tween
	if old_tween != null and old_tween.is_valid():
		old_tween.kill()
	# Узел работает и на паузе (process_mode = Always), его твины тоже
	var tween: Tween = create_tween()
	_fade_tweens[player] = tween
	return tween

func play_page_next():
	page_next.play()
	
func play_page_prev():
	page_prev.play()

func play_leafs():
	leafs.play()

func play_magnifier_use():
	magnifier_use.play()

func play_magnifier_take():
	magnifier_take.play()
	
func play_new_plant():
	new_plants.play()
	
func play_plants_grow():
	plants_grow.play()

func play_bag_sound():
	bag.play()
	
func play_book_close():
	book_close.play()
	
func play_book_open():
	book_open.play()
	
func play_knife():
	knife.play()
	
func play_lose():
	lose.play()

func play_watering_can_take():
	watering_can_take.play()
	
func play_watering_can_use():
	watering_can_use.play()

func play_rake_take():
	rake_take.play()
	
func play_rake_use():
	rake_use.play()
	
func play_win():
	win.play()
	
func play_button_hover():
	button_hovered.play()

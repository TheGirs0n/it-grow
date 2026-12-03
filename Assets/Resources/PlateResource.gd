extends Resource
class_name PlantResource

## Текстовые поля хранят ключи перевода из Assets/Translation/Localization.csv
## (например "PLANT_RESOURCE_DESCRIPTION_1"), а не сам текст. Поля однострочные:
## в многострочном редакторе ключ легко получал лишний перенос строки и переставал находиться.

@export var plant_grow_stage_textures : Array[CompressedTexture2D]
@export var plant_name : String
@export var plant_cool_name : String
@export var plant_description : String
@export var plant_cool_description : String
@export var plant_smell : String
@export var plant_energy : String
@export var plant_leaf : Array[CompressedTexture2D]
@export var plant_juice_density : Array[CompressedTexture2D]
@export var plant_care_stages : Array[GlobalEnums.PLANT_CARE_TYPE]

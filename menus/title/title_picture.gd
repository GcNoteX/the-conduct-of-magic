@tool
class_name TitlePicture
extends Resource

## A picture for the title screen, with the name of the game drawn in it

const SIZE := Vector2(1920, 1080)

## What is behind all the layers
@export var back: Texture2D
## From back to front
@export var layers: Array[TitleLayer] = []
## The calm part of the picture, where the menu goes
@export var menu_area: Rect2 = Rect2(0, 0, 370, 460)
## How the menu looks on this picture, or nothing for the same look as everywhere else
@export var menu_theme: Theme

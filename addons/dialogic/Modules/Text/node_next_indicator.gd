@icon("node_next_indicator_icon.svg")
class_name DialogicNode_NextIndicator
extends Control

## Node that is shown when the text is fully revealed.
## The default implementation allows to set an icon and animation.


@export var enabled := true

## If true the next indicator will also be shown if the text is a question.
@export var show_on_questions := false
## If true the next indicator will be shown even if dialogic will autocontinue.
@export var show_on_autoadvance := false

enum Animations {BOUNCE, BLINK, NONE}

## What animation should the indicator do.
@export var animation := Animations.BOUNCE

var texture_rect: TextureRect

## Set the image to use as the indicator.
@export var texture: Texture2D = preload("res://addons/dialogic/Example Assets/next-indicator/next-indicator.png") as Texture2D:
	set(_texture):
		if texture == _texture: return
		texture = _texture
		if texture_rect:
			texture_rect.texture = _texture

@export var texture_size := Vector2(32,32):
	set(_texture_size):
		if texture_size == _texture_size: return
		texture_size = _texture_size
		if texture_rect:
			texture_rect.size = _texture_size
			texture_rect.position = -_texture_size

@export var indicator_offset := Vector2(0, 0):
	set(_indicator_offset):
		if indicator_offset == _indicator_offset: return
		indicator_offset = _indicator_offset
		if texture_rect:
			texture_rect.position = _indicator_offset

var tween: Tween

func _ready() -> void:
	add_to_group(&'dialogic_next_indicator')
	gui_input.connect(_on_gui_input)
	
	texture_rect = TextureRect.new()
	texture_rect.name = &'Texture'
	texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	texture_rect.size = texture_size
	texture_rect.position = -texture_size
	add_child(texture_rect)
	
	texture_rect.texture = texture
	
	hide()
	visibility_changed.connect(_on_visibility_changed)


func _on_gui_input(event: InputEvent) -> void:
	DialogicUtil.autoload().Inputs.handle_node_gui_input(event)


func _on_visibility_changed() -> void:
	if visible:
		play_animation(animation, 0.6)
	
		if indicator_offset != Vector2.ZERO:
			texture_rect.position = indicator_offset
	elif tween:
		tween.kill()


func play_animation(current_animation: int, time:float) -> void:
	# clean up previous tween
	if tween:
		tween.kill()
	
	match current_animation:
		Animations.BOUNCE:
			tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
			
			const distance := 4.0
			offset_transform_enabled = true
			offset_transform_visual_only = false
			
			tween.tween_property(self, ^'offset_transform_position:y', distance, time*0.5).from(0.0)
			tween.tween_property(self, ^'offset_transform_position:y', 0.0, time*0.5)
		Animations.BLINK:
			tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
			
			tween.tween_property(self, ^'modulate:a', 0, time*0.5).from(1)
			tween.tween_property(self, ^'modulate:a', 1, time*0.5)

extends PanelContainer

@onready var dialogic: DialogicGameHandler = DialogicUtil.autoload()

func _ready() -> void:
	%PortraitContainers.button_pressed = owner.settings.get("portrait_container_debug", false)

	dialogic.event_handled.connect(_update_timeline_info_label)
	dialogic.state_changed.connect(_update_state_label)



func _update_timeline_info_label(_ignore="") -> void:
	if dialogic.current_timeline == null:
		%TimelineInfo.text = "Timeline: < No Timeline >"
	else:
		%TimelineInfo.text = "Timeline: "+dialogic.current_timeline.get_identifier()
		%TimelineInfo.text += "\nEvent "+str(dialogic.current_event_idx)+": "+dialogic.current_timeline_events[dialogic.current_event_idx].event_name


func _update_state_label(new_state:int) -> void:
	%StateInfo.text = "State: "+["Idle", "RevealingText", "Animating", "AwaitingChoice", "Waiting"][new_state]

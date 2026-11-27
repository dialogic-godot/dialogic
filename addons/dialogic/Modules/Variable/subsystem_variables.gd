extends DialogicSubsystem

## Subsystem that manages variables and allows to access them.

## Emitted if a dialogic variable changes, gives a dictionary with the following keys:[br]
## [br]
## Key         |   Value Type  | Value [br]
## ----------- | ------------- | ----- [br]
## `variable`  | [type String] | The name of the variable that is getting changed. [br]
## `new_value` | [type Variant]| The value that [variable] has after the change (the result). [br]
signal variable_changed(info:Dictionary)

## Emitted on a set variable event, gives a dictionary with the following keys:[br]
## [br]
## Key         |   Value Type  | Value [br]
## ----------- | ------------- | ----- [br]
## `variable`  | [type String] | The name of the variable that is getting changed. [br]
## `orig_value`| [type Variant]| The value that [variable] had before. [br]
## `new_value` | [type Variant]| The value that [variable] has after the change (the result). [br]
## `value`     | [type Variant]| The value that the variable is changed by/to. [br]
## `value_str` | [type String] | Whatever has been given as the value (not interpreted, so a variable is just a string).[br]
@warning_ignore("unused_signal") # This is emitted from the variable event
signal variable_was_set(info:Dictionary)

@export_group("State")
@export var var_storage := {}

var special_variable_regex := RegEx.create_from_string(r'(?<type>@|\$)(?<identifier>(\w+)|("[^\}"]+"))')

#region STATE
####################################################################################################

func _clear_state(clear_flag:=DialogicGameHandler.ClearFlags.FULL_CLEAR):
	# loading default variables
	if not clear_flag & DialogicGameHandler.ClearFlags.KEEP_VARIABLES:
		reset()


func _load_state(load_flag:=LoadFlags.FULL_LOAD):
	if load_flag == LoadFlags.ONLY_DNODES:
		return
	var_storage = merge_folder(var_storage, ProjectSettings.get_setting('dialogic/variables', {}).duplicate(true))

#endregion


#region MAIN METHODS
####################################################################################################

## This function will try to get the value of variables provided inside curly brackets
## and replace them with their values.
## It will:
## - look for the strings to replace
## - search all autoloads
## - try to get the value from context
##
## So if you provide a string like `Hello, how are you doing {Game.player_name}
## it will try to search for an autoload with the name `Game` and get the value
## of `player_name` to replace it.
func parse_variables(text:String) -> String:
	# First some dirty checks to avoid parsing
	if not '{' in text:
		return text

	# Trying to extract the curly brackets from the text
	var regex := RegEx.new()
	regex.compile(r"(?<!\\)\{(?<variable>([^{}]|\{[^}]*\})*)\}")

	var parsed := text.replace('\\{', '{')
	for result in regex.search_all(text):
		var value: Variant = get_variable(result.get_string('variable'), "<NOT FOUND>")
		parsed = parsed.replace("{"+result.get_string('variable')+"}", str(value))

	return parsed


func set_variable(variable_name: String, value: Variant) -> bool:
	variable_name = variable_name.trim_prefix('{').trim_suffix('}')

	# First assume this is a simple dialogic variable
	if has(variable_name):
		DialogicUtil._set_value_in_dictionary(variable_name, var_storage, value)
		variable_changed.emit({'variable':variable_name, 'new_value':value})
		return true

	elif variable_name.begins_with("$") or variable_name.begins_with("@"):
		var result := special_variable_regex.search(variable_name)
		if result.get_string("type") == "@":
			return set_special_variable("@CHARACTER", result.get_string("identifier"), variable_name.trim_prefix(result.get_string()).trim_prefix("."), value)
		else:
			return set_special_variable("$TIMELINE", result.get_string("identifier"), variable_name.trim_prefix(result.get_string()).trim_prefix("."), value)

	# Then assume this is an autoload variable
	elif '.' in variable_name:
		var from := variable_name.get_slice('.', 0)
		var variable := variable_name.trim_prefix(from+'.')

		var autoloads := get_autoloads()
		var object: Object = null
		if from in autoloads:
			object = autoloads[from]
			while variable.count("."):
				from = variable.get_slice('.', 0)
				if from in object and object.get(from) is Object:
					object = object.get(from)
				variable = variable.trim_prefix(from+'.')

		if object:
			var sub_idx := ""
			if '[' in variable:
				sub_idx = variable.substr(variable.find('['))
			variable = variable.trim_suffix(sub_idx)
			sub_idx = sub_idx.trim_prefix('[').trim_suffix(']')

			if variable in object:
				match typeof(object.get(variable)):
					TYPE_ARRAY:
						if not sub_idx:
							if typeof(value) == TYPE_ARRAY:
								object.set(variable, value)
								return true
						elif sub_idx.is_valid_float():
							object.get(variable).remove_at(int(sub_idx))
							object.get(variable).insert(int(sub_idx), value)
							return true
					TYPE_DICTIONARY:
						if not sub_idx:
							if typeof(value) == TYPE_DICTIONARY:
								object.set(variable, value)
								return true
						else:
							object.get(variable).merge({str_to_var(sub_idx):value}, true)
							return true
					_:
						object.set(variable, value)
						return true

	printerr("[Dialogic] Tried setting non-existant variable '"+variable_name+"'.")
	return false


func get_variable(variable_path:String, default: Variant = null, no_warning := false) -> Variant:
	if variable_path.begins_with('{') and variable_path.ends_with('}') and variable_path.count('{') == 1:
		variable_path = variable_path.trim_prefix('{').trim_suffix('}')

	# First assume this is just a single variable
	var value: Variant = DialogicUtil._get_value_in_dictionary(variable_path, var_storage)
	if value != null:
		return value
	elif variable_path.begins_with("$") or variable_path.begins_with("@"):
		var result := special_variable_regex.search(variable_path)
		if result.get_string("type") == "@":
			return get_special_variable("@CHARACTER", result.get_string("identifier"), variable_path.trim_prefix(result.get_string()).trim_prefix("."), default)
		else:
			return get_special_variable("$TIMELINE", result.get_string("identifier"), variable_path.trim_prefix(result.get_string()).trim_prefix("."), default)

	# Second assume this is an expression.
	else:
		value = dialogic.Expressions.execute_string(variable_path, null, no_warning)
		if value != null:
			return value

	return default


func get_special_variable(type:String, identifier:String, variable_path:String, default:Variant = null) -> Variant:
	if not type in var_storage:
		printerr("[Dialogic] Attempt to access special varible of type {0} that doesn't exist. ({1}.{2})".format([type, identifier, variable_path]))
		return default

	if identifier.begins_with('"'):
		identifier = identifier.trim_prefix('"').trim_suffix('"')

	var folder: VariableFolder
	if type == "@CHARACTER":
		if not identifier in DialogicResourceUtil.get_character_directory():
			printerr("[Dialogic] Attempt to access special variable of character with identifier {0} but wasn't found.".format([identifier]))
			return default

		folder = get("@CHARACTER")

	elif type == "$TIMELINE":
		if not identifier in DialogicResourceUtil.get_timeline_directory():
			printerr("[Dialogic] Attempt to access special variable of timeline with identifier {0} but wasn't found.".format([identifier]))
			return default

		folder = get("$TIMELINE")

	if not folder.has(variable_path):
		printerr("[Dialogic] Attempt to access special variable '{0}' on a {1}, which is not setup.".format([variable_path, type]))
		return default

	var default_value: Variant = DialogicUtil._get_value_in_dictionary(variable_path, folder.data, default)

	return DialogicUtil._get_value_in_dictionary(type[0]+identifier+"."+variable_path, folder.data, default_value)



func set_special_variable(type:String, identifier:String, variable_path:String, value:Variant) -> bool:
	if not type in var_storage:
		printerr("[Dialogic] Attempt to access special varible of type {0} that doesn't exist. ({1}.{2})".format([type, identifier, variable_path]))
		return false

	if identifier.begins_with('"'):
		identifier = identifier.trim_prefix('"').trim_suffix('"')

	var folder: VariableFolder
	folder = get(type)

	if type == "@CHARACTER":
		if not identifier in DialogicResourceUtil.get_character_directory():
			printerr("[Dialogic] Attempt to access special variable of character with identifier {0} but wasn't found.".format([identifier]))
			return false

	elif type == "$TIMELINE":
		if not identifier in DialogicResourceUtil.get_timeline_directory():
			printerr("[Dialogic] Attempt to access special variable of timeline with identifier {0} but wasn't found.".format([identifier]))
			return false

	if not folder.has(variable_path):
		printerr("[Dialogic] Attempt to access special variable '{0}' on a {1}, which is not setup.".format([variable_path, type]))
		return false

	DialogicUtil._set_value_in_dictionary(type+"."+type[0]+identifier+"."+variable_path, var_storage, value, true)
	return true


## Resets all variables or a specific variable to the value(s) defined in the variable editor
func reset(variable:="") -> void:
	if variable.is_empty():
		var_storage = ProjectSettings.get_setting("dialogic/variables", {}).duplicate(true)
		var_storage.merge({"@CHARACTER":{}, "$TIMELINE":{}})
		var_storage["@CHARACTER"].merge({})
		var_storage["$TIMELINE"].merge({"visited":0})
	else:
		DialogicUtil._set_value_in_dictionary(variable, var_storage, DialogicUtil._get_value_in_dictionary(variable, ProjectSettings.get_setting('dialogic/variables', {})))


## Returns true if a variable with the given path exists
func has(variable:="") -> bool:
	return DialogicUtil._get_value_in_dictionary(variable, var_storage) != null


## Allows to set dialogic built-in variables
func _set(property, value) -> bool:
	property = str(property)
	var vars: Dictionary = var_storage
	if property in vars.keys():
		if typeof(vars[property]) != TYPE_DICTIONARY:
			vars[property] = value
			return true
		if value is VariableFolder:
			return true
	return false


## Allows to get dialogic built-in variables
func _get(property):
	property = str(property)
	if property in var_storage.keys():
		if typeof(var_storage[property]) == TYPE_DICTIONARY:
			return VariableFolder.new(var_storage[property], property, self)
		else:
			return DialogicUtil.logical_convert(var_storage[property])
	return null


func folders() -> Array:
	var result := []
	for i in var_storage.keys():
		if var_storage[i] is Dictionary:
			result.append(VariableFolder.new(var_storage[i], i, self))
	return result


func variables(_absolute:=false) -> Array:
	var result := []
	for i in var_storage.keys():
		if not var_storage[i] is Dictionary:
			result.append(i)
	return result
#endregion

#region HELPERS
################################################################################

func get_autoloads() -> Dictionary:
	var autoloads := {}
	for node: Node in get_tree().root.get_children():
		autoloads[node.name] = node
	return autoloads


func merge_folder(new:Dictionary, defs:Dictionary) -> Dictionary:
	# also go through all groups in this folder
	for x in new.keys():
		if x in defs and typeof(new[x]) == TYPE_DICTIONARY:
			new[x] = merge_folder(new[x], defs[x])
	# add all new variables
	for x in defs.keys():
		if not x in new:
			new[x] = defs[x]
	return new

#endregion

#region VARIABLE FOLDER
################################################################################
class VariableFolder:
	var data := {}
	var path := ""
	var outside: DialogicSubsystem

	func _init(_data:Dictionary, _path:String, _outside:DialogicSubsystem):
		data = _data
		path = _path
		outside = _outside


	func _get(property:StringName):
		property = str(property)
		if property in data:
			if typeof(data[property]) == TYPE_DICTIONARY:
				return VariableFolder.new(data[property], path+"."+property, outside)
			else:
				return DialogicUtil.logical_convert(data[property])
		return null


	func _set(property:StringName, value:Variant) -> bool:
		property = str(property)
		if not value is VariableFolder:
			DialogicUtil._set_value_in_dictionary(path+"."+property, outside.var_storage, value)
		return true


	func has(key:String) -> bool:
		if not "." in key:
			return key in data

		var next := key.get_slice(".", 0)
		if next in data:
			var folder: VariableFolder = self.get(next)
			return folder.has(key.trim_prefix(next+"."))
		return key in data


	func folders() -> Array:
		var result := []
		for i in data.keys():
			if data[i] is Dictionary:
				result.append(VariableFolder.new(data[i], path+"."+i, outside))
		return result


	func variables(absolute:=false) -> Array:
		var result := []
		for i in data.keys():
			if not data[i] is Dictionary:
				if absolute:
					result.append(path+'.'+i)
				else:
					result.append(i)
		return result

#endregion

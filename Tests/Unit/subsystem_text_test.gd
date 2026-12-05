extends GdUnitTestSuite

const VALID_SPEAKER_PATH := "unit_test_character"


func test_build_character_directory() -> void:
	DialogicResourceUtil.update()


## We ensure that missing a speaker will return null.
func test_missing_current_speaker() -> void:
	var null_speaker := DialogicUtil.autoload().Text.get_current_speaker()

	assert(null_speaker == null, "Current speaker is not null.")


## We ensure invalid speaker paths return the correct value.
func test_set_invalid_current_speaker() -> void:
	DialogicUtil.autoload().Text.speaker_identifier = "Invalid Speaker Path"
	var current_speaker := DialogicUtil.autoload().Text.get_current_speaker()

	assert(current_speaker == null, "Invalid speaker must be invalid, but is valid.")


## We ensure valid speaker paths return a valid [class DialogicCharacter] and
## the path is set correctly.
func test_set_valid_current_speaker() -> void:
	DialogicUtil.autoload().Text.speaker_identifier = VALID_SPEAKER_PATH
	var current_speaker := DialogicUtil.autoload().Text.get_current_speaker()

	assert(not current_speaker == null, "Valid speaker must be valid, but is invalid.")
	assert(current_speaker.get_identifier() == VALID_SPEAKER_PATH, "Valid speaker path is not set correctly.")


## Random selection (<a/b>) only counts a "/" outside of BBCode tags,
## so a closing tag like [/b] doesn't turn a plain "<" and ">" into a selection.
func test_random_selection_ignores_slash_in_bbcode_tags() -> void:
	var text_subsystem := DialogicUtil.autoload().Text

	var plain := "I <3 [b]Dante[/b] more than Vergil. >_<"
	assert_str(text_subsystem.modifier_random_selection(plain)).is_equal(plain)

	var no_slash := "I <3 you. >_<"
	assert_str(text_subsystem.modifier_random_selection(no_slash)).is_equal(no_slash)


func test_random_selection_with_bbcode_in_options() -> void:
	var text_subsystem := DialogicUtil.autoload().Text

	var options := ["I like [b]Dante[/b] more! >_<", "I like Vergil more! >_<"]
	for i in 20:
		var result: String = text_subsystem.modifier_random_selection("I like <[b]Dante[/b]/Vergil> more! >_<")
		assert_array(options).contains([result])
		assert_array(["a", "b"]).contains([text_subsystem.modifier_random_selection("<a/b>")])


func test_random_selection_after_plain_angle_bracket() -> void:
	var text_subsystem := DialogicUtil.autoload().Text

	var options := ["I <3 [b]you[/b], Dante", "I <3 [b]you[/b], Vergil"]
	for i in 20:
		var result: String = text_subsystem.modifier_random_selection("I <3 [b]you[/b], <Dante/Vergil>")
		assert_array(options).contains([result])

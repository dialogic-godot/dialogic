## This test suite checks that saved states don't share data with the subsystems.
extends GdUnitTestSuite

func after_test() -> void:
	Dialogic.Portraits.portraits.clear()


func test_packed_state_survives_clear() -> void:
	Dialogic.Portraits.portraits["mainChar"] = {"portrait": "", "position_id": "right"}
	var state := Dialogic.Portraits.get_state()

	Dialogic.Portraits.portraits.clear()

	assert_dict(state["portraits"]).contains_key_value("mainChar", {"portrait": "", "position_id": "right"})


func test_packed_state_survives_nested_change() -> void:
	Dialogic.Portraits.portraits["mainChar"] = {"portrait": "", "position_id": "right"}
	var state := Dialogic.Portraits.get_state()

	Dialogic.Portraits.portraits["mainChar"]["position_id"] = "left"

	assert_str(state["portraits"]["mainChar"]["position_id"]).is_equal("right")


func test_loaded_state_is_not_shared() -> void:
	var state := {"portraits": {"mainChar": {"portrait": "", "position_id": "right"}}}
	Dialogic.Portraits.unpack_state(state)

	Dialogic.Portraits.portraits.clear()

	assert_dict(state["portraits"]).contains_key_value("mainChar", {"portrait": "", "position_id": "right"})

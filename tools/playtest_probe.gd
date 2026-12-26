extends SceneTree
## Check the actual user directory before allowing interactive play.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var actual := OS.get_user_data_dir().get_file()
	if args.size()!=1 or not actual.begins_with("Frostmere-QA-") or actual!=args[0] \
			or not ProjectSettings.get_setting("application/config/use_custom_user_dir",false):
		push_error("QA directory mismatch")
		quit(1)
		return
	print("QA_PROFILE_OK "+actual)
	quit()

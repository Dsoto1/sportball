class_name WebProfile
extends RefCounted
## The browser preview has a smaller art budget. The command line switch
## runs the same presentation in native tools, without changing the rules.


static func enabled() -> bool:
	return OS.has_feature("web") or OS.has_feature("web_playtest") or OS.get_cmdline_user_args().has("--web-playtest")


## Keep every club, opponent and player. Only the selectable venues change,
## so the menu, matchup card and wall drill share the same fence and air.
static func select_venue(content: ContentLibrary) -> void:
	var dome := content.park(&"halo_dome")
	assert(dome != null, "Web playtest requires the Halo Dome")
	content.parks.assign([dome])

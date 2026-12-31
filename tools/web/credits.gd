extends SceneTree
## Run from the source project with the Godot version used for the export.
## godot --headless --path . --script res://tools/web/credits.gd -- /path/to/licenses.txt

const CREDITS := """SPORTBALL  •  Browser playtest

Game assets

Kenney — Input Prompts, Interface Sounds and Impact Sounds
https://kenney.nl/

Quaternius — Universal Base Characters and Universal Animation Library
https://quaternius.com/

Binbun3D — Stylized Hit FX (rendered bat contact particles)
https://bun3d.com/

ambientCG — field and architectural materials
https://ambientcg.com/

The above asset packs are available under CC0 1.0 Universal.
https://creativecommons.org/publicdomain/zero/1.0/

Meshy character and equipment models are used under the owner's license.
Baseball motion capture by Adobe Mixamo is licensed for use in the game.
https://www.mixamo.com/

Font notices
"""

const FONTS := {
	"bebas_neue": "Bebas Neue",
	"bungee": "Bungee",
	"montserrat": "Montserrat",
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("Expected a path to licenses.txt")
		quit(1)
		return
	var sections := PackedStringArray([CREDITS])
	for font in FONTS:
		var path := "res://assets/third_party/fonts/%s/OFL.txt" % font
		var license := FileAccess.get_file_as_string(path).replace("\r\n", "\n")
		if not license.contains("Copyright") or not license.contains("SIL OPEN FONT LICENSE"):
			printerr("Missing or invalid font license at ", path)
			quit(1)
			return
		sections.append(FONTS[font] + "\n" + license)

	sections.append("Godot Engine %s — MIT license\nhttps://godotengine.org/license/\n\n%s" % [
		Engine.get_version_info().string, Engine.get_license_text()])
	# Include the full notices shipped with this engine, including components
	# that may be absent from an individual platform's export template.
	sections.append("Godot Engine component notices")
	for component in Engine.get_copyright_info():
		var lines := PackedStringArray([component.name])
		for part in component.parts:
			lines.append("Files: " + ", ".join(part.files))
			for owner in part.copyright:
				lines.append("Copyright " + owner)
			lines.append("License: " + part.license)
		sections.append("\n".join(lines))
	var texts := Engine.get_license_info()
	var names := texts.keys()
	names.sort()
	for name in names:
		sections.append(name + "\n\n" + texts[name])

	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if file == null or not file.store_string("\n\n".join(sections) + "\n"):
		printerr("Could not write ", args[0])
		quit(1)
		return
	file.close()
	quit()

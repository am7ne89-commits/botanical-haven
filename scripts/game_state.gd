extends Node
## Autoload "GameState" (project.godot): reachable from every script,
## including static functions, without relying on the class cache.
## The player's choices made on the title screen, in one place:
##   selected_language  "fr", "en" or "ar" (I18n; also kept in
##                      save_game.json's settings by RoomSave)
##   game_mode          "story"      Mode Histoire: guided progression
##                      "sandbox"    Mode Libre & Détente: everything free
##                      "challenge"  Défi Maître Alchimiste: faster rushes,
##                                   complex remedies, higher stakes
## Stored in user://settings.cfg (GameSettings); the save records them too.

const MODES := ["story", "sandbox", "challenge"]

## Fired when the player picks another language: every visible text has
## already been put into the new language (I18n.retranslate); panels that
## build formatted texts listen to rebuild them.
signal language_changed(code: String)


func _ready() -> void:
	var i18n := get_node_or_null("/root/I18n")
	if i18n:
		i18n.language_changed.connect(func(code: String): language_changed.emit(code))


static func selected_language() -> String:
	return str(GameSettings.get_value("language", "fr"))


static func set_language(code: String) -> void:
	var i18n := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("I18n")
	if i18n:
		i18n.set_language(code)
	else:
		GameSettings.set_value("language", code)
		TranslationServer.set_locale(code)


static func game_mode() -> String:
	return GameSettings.game_mode()


static func set_game_mode(mode: String) -> void:
	if MODES.has(mode):
		GameSettings.set_value("game_mode", mode)


## The Master Alchemist Challenge rules (the rest plays like the story mode).
static func is_challenge() -> bool:
	return game_mode() == "challenge"

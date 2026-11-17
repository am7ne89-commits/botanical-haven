class_name DialogueManager
extends Node
## DialogueManager: plays conversations in the dialogue box. A conversation
## is a list of lines told one after another ("Suivant"), the last one with
## the choices you give it. Lines can come straight from code or from the
## "lines" of data/dialogues.json by key, with {placeholders} filled in.
##
##   dialogues.tell(person, ["Bonjour !", "J'ai un projet."], [["D'accord", callback]])
##   dialogues.tell_key(person, "consult_intro", {"room": "Salon"}, choices)

signal finished

@export var dialogue: Control

var _queue: Array = []
var _person := {}
var _choices: Array = []


func is_open() -> bool:
	return dialogue != null and dialogue.is_open()


## Tells the lines in order; the last one shows `choices` ([[label, Callable], ...]).
## With no choices, the last line gets a simple "OK".
func tell(person: Dictionary, lines: Array, choices: Array = []) -> void:
	if dialogue == null or lines.is_empty():
		return
	_person = person
	_queue = lines.duplicate()
	_choices = choices if not choices.is_empty() else [["OK", Callable()]]
	_next()


## Lines from data/dialogues.json ("lines" → key → list of strings or a list
## of alternatives to pick from), with {name}-style placeholders.
func tell_key(person: Dictionary, key: String, values: Dictionary, choices: Array = []) -> void:
	tell(person, lines_for(key, values), choices)


static func lines_for(key: String, values: Dictionary) -> Array:
	# The lines in the player's language when there are some ("lines_en"...).
	var data := GameData.load_file("dialogues.json")
	var localized: Dictionary = data.get("lines_" + TranslationServer.get_locale().substr(0, 2), {})
	var entry = localized.get(key, data.get("lines", {}).get(key, []))
	var lines := []
	for line in entry:
		# A nested list means "one of these, at random".
		var text: String = line[randi() % line.size()] if line is Array else str(line)
		lines.append(text.format(values))
	return lines


func _next() -> void:
	var line: String = _queue.pop_front()
	if _queue.is_empty():
		var wrapped := []
		for choice in _choices:
			wrapped.append([choice[0], _finish.bind(choice[1])])
		dialogue.say(_person, line, wrapped)
	else:
		dialogue.say(_person, line, [["Suivant", _next]])


func _finish(action: Callable) -> void:
	finished.emit()
	if action.is_valid():
		action.call()

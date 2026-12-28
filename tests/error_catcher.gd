class_name ErrorCatcher
extends Logger
## Vangt foutmeldingen van de engine op tijdens een test. Een scriptfout breekt
## een test af vóór zijn controles; zonder dit leek zo'n test geslaagd.

var _errors: PackedStringArray = []
## Meldingen kunnen van een andere thread komen.
var _lock := Mutex.new()


func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	_lock.lock()
	_errors.append("%s (%s:%d)" % [rationale if not rationale.is_empty() else code, file, line])
	_lock.unlock()


## Alles sinds de vorige keer.
func take() -> PackedStringArray:
	_lock.lock()
	var result := _errors.duplicate()
	_errors.clear()
	_lock.unlock()
	return result

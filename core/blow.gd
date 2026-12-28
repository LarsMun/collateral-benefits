class_name Blow
extends RefCounted
## Eén klap, steek of worp. Wie raakt maakt hem; wie geraakt wordt bepaalt zelf
## wat er gebeurt via `receive_blow(blow) -> Result`.

enum Result { HIT, BLOCKED, DODGED, IGNORED }

## Oorzaak, zoals voor de melding: &"pencil", &"clipboard", &"thrown", &"fist", &"baton".
var kind: StringName
## Van 100. De speler heeft drie gewone klappen (34) in zich.
var damage: float = 34.0
## Vlakke richting waarin de klap duwt, en hoe hard (m/s).
var direction: Vector3 = Vector3.FORWARD
var force: float = 2.5
## Waar hij raakt, in de wereld.
var point: Vector3
var source: Node3D
## Een zware klap: niet af te weren met het klembord, wel te ontwijken.
var is_heavy: bool = false


static func make(by: Node3D, blow_kind: StringName, at: Vector3, toward: Vector3, hurt: float = 34.0) -> Blow:
	var blow := Blow.new()
	blow.source = by
	blow.kind = blow_kind
	blow.point = at
	blow.direction = Vector3(toward.x, 0.0, toward.z).normalized()
	blow.damage = hurt
	return blow

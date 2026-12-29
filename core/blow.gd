class_name Blow
extends RefCounted
## One blow, stab or throw. Whoever hits makes it; whoever is hit decides
## what happens via `receive_blow(blow) -> Result`.

enum Result { HIT, BLOCKED, DODGED, IGNORED }

## Cause, as for the report: &"pencil", &"clipboard", &"thrown", &"fist", &"baton".
var kind: StringName
## Out of 100. The player can take three ordinary blows (34).
var damage: float = 34.0
## Flat direction the blow pushes in, and how hard (m/s).
var direction: Vector3 = Vector3.FORWARD
var force: float = 2.5
## Where it hits, in the world.
var point: Vector3
var source: Node3D
## A heavy blow: cannot be parried with the clipboard, but can be dodged.
var is_heavy: bool = false


static func make(by: Node3D, blow_kind: StringName, at: Vector3, toward: Vector3, hurt: float = 34.0) -> Blow:
	var blow := Blow.new()
	blow.source = by
	blow.kind = blow_kind
	blow.point = at
	blow.direction = Vector3(toward.x, 0.0, toward.z).normalized()
	blow.damage = hurt
	return blow

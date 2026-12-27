class_name RoutePoint
extends Marker3D
## Routepunt met eigen gedrag. Een gewone Marker3D werkt ook; dan gelden de
## waarden van de bewaker zelf.

@export var wait_time: float = 1.0
## Kijkt tijdens het wachten in de richting van dit punt (zijn -Z-as).
@export var look: bool = false

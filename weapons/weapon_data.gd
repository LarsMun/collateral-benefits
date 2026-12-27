class_name WeaponData
extends Resource
## Alle waarden van een wapen. Nieuw wapen: dupliceer een .tres en pas hem aan.

@export var display_name: String = "Wapen"
@export var damage: float = 25.0
@export var shots_per_second: float = 6.0
@export var bullet_speed: float = 45.0
@export var max_range: float = 40.0
@export_range(0.0, 20.0, 0.1) var spread_degrees: float = 1.5
## Tot op deze afstand horen bewakers waar een kogel inslaat. 0 is geluidloos.
@export var noise_radius: float = 0.0

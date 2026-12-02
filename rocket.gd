extends RigidBody3D

@onready var rocket: RigidBody3D = $"."

@onready var main_nozzle: Marker3D = $GimbalPivot/MainNozzle

func _ready() -> void:
	pass
	
func _process(_delta: float) -> void:
	pass

class_name BuildingData
extends Resource

## Configuration resource describing a buildable stronghold structure's progression.

@export var id: String = "wooden_wall"
@export var display_name: String = "Fortified Gate"
@export var description: String = "Blocks enemies at gate gaps while allies pass freely."
@export var max_level: int = 3
@export var costs: Array[int] = [15, 30, 55]
@export var max_hps: Array[float] = [180.0, 340.0, 580.0]
@export var is_gate_barrier: bool = false

extends Node3D

## Explosion effect that plays and then frees itself

@onready var particles: GPUParticles3D = $Particles
@onready var flash: MeshInstance3D = $Flash
@onready var timer: Timer = $Timer

var flash_scale: float = 1.0

func _ready() -> void:
	# Start the explosion
	if particles:
		particles.emitting = true
	flash_scale = 1.0
	timer.start()

func _process(delta: float) -> void:
	# Expand and fade the flash
	if flash:
		flash_scale += delta * 50
		flash.scale = Vector3.ONE * flash_scale
		var mat = flash.get_surface_override_material(0)
		if mat:
			var alpha = max(0, 1.0 - (flash_scale / 30.0))
			mat.albedo_color.a = alpha

func _on_timer_timeout() -> void:
	queue_free()

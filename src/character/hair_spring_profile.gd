class_name HairSpringProfile
extends Resource
## Artist-tunable dynamics, shared as definitions; particle state stays per actor.
@export var stiffness: Dictionary[String, float] = {"tail":75.0,"side":150.0,"fringe":240.0,"nape":180.0}
@export var damping: Dictionary[String, float] = {"tail":7.5,"side":10.0,"fringe":13.0,"nape":11.0}
@export var gravity: Dictionary[String, float] = {"tail":2.0,"side":0.8,"fringe":0.4,"nape":0.7}
@export var max_bend_degrees: Dictionary[String, float] = {"tail":43.0,"side":17.2,"fringe":8.6,"nape":14.3}

func configure(chain: HairChainSimulator, kind: String) -> void:
	chain.stiffness = clampf(stiffness.get(kind,75.0),10.0,500.0)
	chain.damping = clampf(damping.get(kind,8.0),1.0,30.0)
	chain.gravity = clampf(gravity.get(kind,1.0),0.0,10.0)
	chain.max_angle = deg_to_rad(clampf(max_bend_degrees.get(kind,30.0),1.0,70.0))

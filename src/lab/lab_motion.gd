class_name LabMotion
extends Resource
## Compact, shared rest-relative motion. No FBX scenes are needed at runtime.
@export var label: String = ""
@export var source_id: String = ""
@export var source_sha256: String = ""
@export var duration: float = 0.0
@export var frame_count: int = 0
@export var human_names: PackedStringArray = []
@export var samples: PackedByteArray = []

func stride() -> int:
	return human_names.size()*8+4

func valid() -> bool:
	return duration > 0.0 and frame_count >= 2 and samples.size() == frame_count*stride() and not human_names.is_empty()

func rotation_at(frame: int, human: int) -> Quaternion:
	var offset := frame*stride()+human*8
	return Quaternion(samples.decode_s16(offset)/32767.0, samples.decode_s16(offset+2)/32767.0, samples.decode_s16(offset+4)/32767.0, samples.decode_s16(offset+6)/32767.0).normalized()

func hip_ratio_at(frame: int) -> float:
	return samples.decode_float(frame*stride()+human_names.size()*8)

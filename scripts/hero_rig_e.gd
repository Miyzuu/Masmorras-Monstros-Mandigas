extends SubViewport
class_name HeroRigE

const PARTS_PATH := "res://assets/art/characters/rig/e"
const WALK_ANIMATION := "walk_e"
const LOOP_DURATION := 0.6
const POSE_COUNT := 6
const KEY_TIMES := [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6]
const PELVIS_PIVOT := Vector2(59.0, 80.0)
const TORSO_PIVOT := Vector2(59.0, 62.0)
const HEAD_PIVOT := Vector2(59.0, 52.0)
const RIFLE_PIVOT := Vector2(66.0, 69.0)
const BACK_BOOT_PIVOT := Vector2(51.0, 112.0)
const FRONT_BOOT_PIVOT := Vector2(66.0, 113.0)
const GRIP_FAR := Vector2(62.0, 66.0)
const GRIP_NEAR := Vector2(70.0, 77.0)

const PART_ORDER := [
	"00_capa_traseira",
	"01_perna_distante_coxa",
	"02_perna_distante_canela",
	"03_perna_distante_bota",
	"04_braco_distante_superior",
	"05_braco_distante_antebraco",
	"06_torso",
	"07_pelve",
	"08_perna_proxima_coxa",
	"09_perna_proxima_canela",
	"10_perna_proxima_bota",
	"11_cabeca_chapeu",
	"12_rifle",
	"13_mao_distante",
	"14_mao_proxima",
	"15_braco_proximo_superior",
	"16_braco_proximo_antebraco",
]

const PARTS := {
	"00_capa_traseira": {"offset": Vector2(38, 45), "pivot": Vector2(54, 52)},
	"01_perna_distante_coxa": {"offset": Vector2(43, 91), "pivot": Vector2(55, 96)},
	"02_perna_distante_canela": {"offset": Vector2(43, 102), "pivot": Vector2(52, 103)},
	"03_perna_distante_bota": {"offset": Vector2(42, 111), "pivot": BACK_BOOT_PIVOT},
	"04_braco_distante_superior": {"offset": Vector2(48, 45), "pivot": Vector2(55, 50)},
	"05_braco_distante_antebraco": {"offset": Vector2(52, 58), "pivot": Vector2(59, 62)},
	"06_torso": {"offset": Vector2(50, 48), "pivot": TORSO_PIVOT},
	"07_pelve": {"offset": Vector2(52, 77), "pivot": PELVIS_PIVOT},
	"08_perna_proxima_coxa": {"offset": Vector2(58, 95), "pivot": Vector2(63, 96)},
	"09_perna_proxima_canela": {"offset": Vector2(58, 103), "pivot": Vector2(65, 104)},
	"10_perna_proxima_bota": {"offset": Vector2(59, 112), "pivot": FRONT_BOOT_PIVOT},
	"11_cabeca_chapeu": {"offset": Vector2(42, 24), "pivot": HEAD_PIVOT},
	"12_rifle": {"offset": Vector2(66, 73), "pivot": RIFLE_PIVOT},
	"13_mao_distante": {"offset": Vector2(57, 61), "pivot": GRIP_FAR},
	"14_mao_proxima": {"offset": Vector2(64, 71), "pivot": GRIP_NEAR},
	"15_braco_proximo_superior": {"offset": Vector2(54, 53), "pivot": Vector2(61, 51)},
	"16_braco_proximo_antebraco": {"offset": Vector2(63, 62), "pivot": Vector2(67, 64)},
}

const PELVIS_Y := [0.0, -1.0, -2.0, -1.0, 0.0, 1.0, 0.0]
const PELVIS_ROTATION := [0.0, 1.5, 0.0, -1.5, 0.0, 1.0, 0.0]
const TORSO_ROTATION := [0.0, -2.0, 0.0, 2.5, 0.0, -1.5, 0.0]
const CAPE_ROTATION := [0.0, 0.0, -1.6, 0.0, 2.0, 0.0, 0.0]
const BACK_HIP_ROTATION := [0.0, 12.0, 8.0, -8.0, -12.0, -6.0, 0.0]
const FRONT_HIP_ROTATION := [0.0, -12.0, -8.0, 8.0, 12.0, 6.0, 0.0]
const BACK_KNEE_ROTATION := [0.0, -14.0, -18.0, -12.0, 12.0, 18.0, 0.0]
const FRONT_KNEE_ROTATION := [0.0, 14.0, 18.0, 12.0, -12.0, -18.0, 0.0]
const BACK_ANKLE_ROTATION := [0.0, 4.0, 6.0, 4.0, -4.0, -6.0, 0.0]
const FRONT_ANKLE_ROTATION := [0.0, -4.0, -6.0, -4.0, 4.0, 6.0, 0.0]
const RIFLE_ROTATION := [0.0, 0.5, 0.0, -0.5, 0.0, 0.5, 0.0]
const BACK_UPPER_ARM_ROTATION := [0.0, 1.0, 2.0, 1.0, 0.0, -1.0, 0.0]
const BACK_FOREARM_ROTATION := [0.0, -2.0, -3.0, -2.0, 0.0, 2.0, 0.0]
const FRONT_UPPER_ARM_ROTATION := [0.0, -1.0, -2.0, -1.0, 0.0, 1.0, 0.0]
const FRONT_FOREARM_ROTATION := [0.0, 2.0, 3.0, 2.0, 0.0, -2.0, 0.0]

@onready var art_128: Node2D = $Art128
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var joints: Dictionary = {}


func _ready() -> void:
	_build_rig()
	_build_walk_animation()
	play_walk()


func play_walk() -> void:
	animation_player.play(WALK_ANIMATION)


func show_rest_pose() -> void:
	animation_player.play(WALK_ANIMATION)
	animation_player.seek(0.0, true)
	animation_player.pause()


func compose_rest_image() -> Image:
	var composed := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	composed.fill(Color.TRANSPARENT)
	var sprites := find_children("*", "Sprite2D", true, false)
	sprites.sort_custom(func(first: Sprite2D, second: Sprite2D) -> bool:
		return int(first.get_meta("part_order")) < int(second.get_meta("part_order"))
	)
	for sprite_value in sprites:
		var sprite := sprite_value as Sprite2D
		var part_id := String(sprite.get_meta("part_id"))
		var image := Image.load_from_file(ProjectSettings.globalize_path("%s/%s.png" % [PARTS_PATH, part_id]))
		var offset := Vector2i(sprite.get_meta("source_offset"))
		composed.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), offset)
	return composed


func _build_rig() -> void:
	var pelvis := _make_joint("Pelvis", "07_pelve", art_128, Vector2.ZERO)
	var torso := _make_joint("Torso", "06_torso", pelvis, PELVIS_PIVOT)
	_make_joint("Cape", "00_capa_traseira", torso, TORSO_PIVOT)
	_make_joint("Head", "11_cabeca_chapeu", torso, TORSO_PIVOT)

	var back_thigh := _make_joint("BackThigh", "01_perna_distante_coxa", pelvis, PELVIS_PIVOT)
	var back_shin := _make_joint("BackShin", "02_perna_distante_canela", back_thigh, Vector2(55, 96))
	_make_joint("BackBoot", "03_perna_distante_bota", back_shin, Vector2(52, 103))
	var front_thigh := _make_joint("FrontThigh", "08_perna_proxima_coxa", pelvis, PELVIS_PIVOT)
	var front_shin := _make_joint("FrontShin", "09_perna_proxima_canela", front_thigh, Vector2(63, 96))
	_make_joint("FrontBoot", "10_perna_proxima_bota", front_shin, Vector2(65, 104))

	var back_upper_arm := _make_joint("BackUpperArm", "04_braco_distante_superior", torso, TORSO_PIVOT)
	_make_joint("BackForearm", "05_braco_distante_antebraco", back_upper_arm, Vector2(55, 50))
	var front_upper_arm := _make_joint("FrontUpperArm", "15_braco_proximo_superior", torso, TORSO_PIVOT)
	_make_joint("FrontForearm", "16_braco_proximo_antebraco", front_upper_arm, Vector2(61, 51))

	var rifle := _make_joint("Rifle", "12_rifle", torso, TORSO_PIVOT)
	var grip_far := Node2D.new()
	grip_far.name = "GripFar"
	grip_far.position = GRIP_FAR - RIFLE_PIVOT
	rifle.add_child(grip_far)
	_make_hand("HandFar", "13_mao_distante", grip_far, GRIP_FAR)
	var grip_near := Node2D.new()
	grip_near.name = "GripNear"
	grip_near.position = GRIP_NEAR - RIFLE_PIVOT
	rifle.add_child(grip_near)
	_make_hand("HandNear", "14_mao_proxima", grip_near, GRIP_NEAR)


func _make_joint(node_name: String, part_id: String, parent: Node2D, parent_global_pivot: Vector2) -> Node2D:
	var data: Dictionary = PARTS[part_id]
	var pivot_global: Vector2 = data["pivot"]
	var joint := Node2D.new()
	joint.name = node_name
	joint.position = pivot_global - parent_global_pivot
	joint.set_meta("rest_position", joint.position)
	parent.add_child(joint)
	_add_sprite(joint, "%sSprite" % node_name, part_id, pivot_global)
	joints[node_name] = joint
	return joint


func _make_hand(node_name: String, part_id: String, parent: Node2D, grip_global: Vector2) -> void:
	_add_sprite(parent, node_name, part_id, grip_global)


func _add_sprite(parent: Node2D, node_name: String, part_id: String, pivot_global: Vector2) -> void:
	var data: Dictionary = PARTS[part_id]
	var piece := Image.load_from_file(ProjectSettings.globalize_path("%s/%s.png" % [PARTS_PATH, part_id]))
	var padded := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	padded.fill(Color.TRANSPARENT)
	padded.blend_rect(piece, Rect2i(Vector2i.ZERO, piece.get_size()), Vector2i(data["offset"]))
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.texture = ImageTexture.create_from_image(padded)
	sprite.centered = false
	sprite.position = -pivot_global
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_as_relative = false
	sprite.z_index = PART_ORDER.find(part_id)
	sprite.set_meta("part_order", sprite.z_index)
	sprite.set_meta("part_id", part_id)
	sprite.set_meta("source_offset", data["offset"])
	parent.add_child(sprite)


func _build_walk_animation() -> void:
	var animation := Animation.new()
	animation.length = LOOP_DURATION
	animation.loop_mode = Animation.LOOP_LINEAR

	var pelvis_positions: Array = []
	var pelvis_rotations := _radians(PELVIS_ROTATION)
	var torso_rotations := _radians(TORSO_ROTATION)
	var head_positions: Array = []
	var head_rotations: Array = []
	var rifle_positions: Array = []
	var rifle_rotations: Array = []
	var back_boot_positions: Array = []
	var back_boot_rotations: Array = []
	var front_boot_positions: Array = []
	var front_boot_rotations: Array = []

	for index in KEY_TIMES.size():
		var pelvis_position := PELVIS_PIVOT + Vector2(0.0, PELVIS_Y[index])
		pelvis_positions.append(pelvis_position)
		var pelvis_transform := Transform2D(pelvis_rotations[index], pelvis_position)
		var torso_local := Transform2D(torso_rotations[index], TORSO_PIVOT - PELVIS_PIVOT)
		var torso_global := pelvis_transform * torso_local

		var head_global := Transform2D(0.0, HEAD_PIVOT)
		var head_local := torso_global.affine_inverse() * head_global
		head_positions.append(head_local.origin)
		head_rotations.append(head_local.get_rotation())

		var rifle_shift := Vector2(0.5, 0.0) if index in [1, 5] else Vector2(-0.5, 0.0) if index == 3 else Vector2.ZERO
		var rifle_global := Transform2D(deg_to_rad(RIFLE_ROTATION[index]), RIFLE_PIVOT + rifle_shift)
		var rifle_local := torso_global.affine_inverse() * rifle_global
		rifle_positions.append(rifle_local.origin)
		rifle_rotations.append(rifle_local.get_rotation())

		var back_thigh_global := pelvis_transform * Transform2D(deg_to_rad(BACK_HIP_ROTATION[index]), Vector2(55, 96) - PELVIS_PIVOT)
		var back_shin_global := back_thigh_global * Transform2D(deg_to_rad(BACK_KNEE_ROTATION[index]), Vector2(52, 103) - Vector2(55, 96))
		var back_step := Vector2(1.0, -1.0) if index == 3 else Vector2(0.0, -1.0) if index == 4 else Vector2.ZERO
		var back_boot_global := Transform2D(deg_to_rad(BACK_ANKLE_ROTATION[index]), BACK_BOOT_PIVOT + back_step)
		var back_boot_local := back_shin_global.affine_inverse() * back_boot_global
		back_boot_positions.append(back_boot_local.origin)
		back_boot_rotations.append(back_boot_local.get_rotation())

		var front_thigh_global := pelvis_transform * Transform2D(deg_to_rad(FRONT_HIP_ROTATION[index]), Vector2(63, 96) - PELVIS_PIVOT)
		var front_shin_global := front_thigh_global * Transform2D(deg_to_rad(FRONT_KNEE_ROTATION[index]), Vector2(65, 104) - Vector2(63, 96))
		var front_step := Vector2(1.0, -1.0) if index == 1 else Vector2(0.0, -1.0) if index == 2 else Vector2.ZERO
		var front_boot_global := Transform2D(deg_to_rad(FRONT_ANKLE_ROTATION[index]), FRONT_BOOT_PIVOT + front_step)
		var front_boot_local := front_shin_global.affine_inverse() * front_boot_global
		front_boot_positions.append(front_boot_local.origin)
		front_boot_rotations.append(front_boot_local.get_rotation())

	_add_track(animation, joints["Pelvis"], "position", pelvis_positions)
	_add_track(animation, joints["Pelvis"], "rotation", pelvis_rotations)
	_add_track(animation, joints["Torso"], "rotation", torso_rotations)
	_add_track(animation, joints["Head"], "position", head_positions)
	_add_track(animation, joints["Head"], "rotation", head_rotations)
	_add_track(animation, joints["Cape"], "rotation", _radians(CAPE_ROTATION))
	_add_track(animation, joints["BackThigh"], "rotation", _radians(BACK_HIP_ROTATION))
	_add_track(animation, joints["BackShin"], "rotation", _radians(BACK_KNEE_ROTATION))
	_add_track(animation, joints["BackBoot"], "position", back_boot_positions)
	_add_track(animation, joints["BackBoot"], "rotation", back_boot_rotations)
	_add_track(animation, joints["FrontThigh"], "rotation", _radians(FRONT_HIP_ROTATION))
	_add_track(animation, joints["FrontShin"], "rotation", _radians(FRONT_KNEE_ROTATION))
	_add_track(animation, joints["FrontBoot"], "position", front_boot_positions)
	_add_track(animation, joints["FrontBoot"], "rotation", front_boot_rotations)
	_add_track(animation, joints["Rifle"], "position", rifle_positions)
	_add_track(animation, joints["Rifle"], "rotation", rifle_rotations)
	_add_track(animation, joints["BackUpperArm"], "rotation", _radians(BACK_UPPER_ARM_ROTATION))
	_add_track(animation, joints["BackForearm"], "rotation", _radians(BACK_FOREARM_ROTATION))
	_add_track(animation, joints["FrontUpperArm"], "rotation", _radians(FRONT_UPPER_ARM_ROTATION))
	_add_track(animation, joints["FrontForearm"], "rotation", _radians(FRONT_FOREARM_ROTATION))

	var library := AnimationLibrary.new()
	library.add_animation(WALK_ANIMATION, animation)
	animation_player.add_animation_library("", library)


func _radians(degrees: Array) -> Array:
	var values: Array = []
	for degree in degrees:
		values.append(deg_to_rad(float(degree)))
	return values


func _add_track(animation: Animation, node: Node2D, property_name: String, values: Array) -> void:
	var track := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track, NodePath("%s:%s" % [get_path_to(node), property_name]))
	animation.track_set_interpolation_type(track, Animation.INTERPOLATION_LINEAR)
	animation.value_track_set_update_mode(track, Animation.UPDATE_CONTINUOUS)
	for index in KEY_TIMES.size():
		animation.track_insert_key(track, KEY_TIMES[index], values[index])

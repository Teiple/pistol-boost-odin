package main

import "core:math/linalg"
import "core:math"
import "core:fmt"

Turret :: struct {
	model          : Model,
	position       : [3]f32,
	aim : struct {
		pitch : f32,
		yaw   : f32,
	},
	fixed_rotation : quaternion128,
}

turret_init :: proc(turret : ^Turret, allocator := context.allocator) {
	model_init_from_glb(&turret.model, #load("assets/models/turret.glb"), allocator = allocator)

	turret.position       = {0.5, 1, 0}
	turret.fixed_rotation = euler_degrees_to_quat({0, 90, 0})
}

turret_update :: proc(turret : ^Turret, ctx : Game_Context, dt : f32) {
	lookat_position := player_get_position(ctx.scene_vars.player, ctx.scene_vars.physics)
	head_position, _:= model_get_bone_global_transform(turret.model, "head", turret_get_world_matrix(turret))
	to_lookat  := lookat_position - head_position
	
	target_pitch := clamp(math.atan2(linalg.length(to_lookat.xz), to_lookat.y), 0, math.to_radians_f32(120))
	target_yaw   := math.atan2(-to_lookat.z, to_lookat.x)

	turret.aim.pitch = rotate_toward_angle(turret.aim.pitch, target_pitch, 5 * dt)
	turret.aim.yaw   = rotate_toward_angle(turret.aim.yaw  , target_yaw  , 4 * dt)

	model_update_bone_by_name(&turret.model, "head", local_rotation = linalg.quaternion_from_pitch_yaw_roll(
		turret.aim.pitch, 0, 0
	))
	model_update_bone_by_name(&turret.model, "body", local_rotation = linalg.quaternion_from_pitch_yaw_roll(
		0, turret.aim.yaw, 0
	))

    model_calculate_hierachy(&turret.model)
}


turret_destroy :: proc(turret : ^Turret) {
    model_destroy(&turret.model)
}

turret_draw :: proc(turret : ^Turret, renderer : ^Renderer) {
	body_mat := turret_get_world_matrix(turret)
	renderer_draw_model(renderer, turret.model, body_mat, wireframe = false, tint = 1)
	renderer_draw_model(renderer, turret.model, body_mat, wireframe = true,  tint = .2)
}

turret_get_world_matrix :: proc(turret : ^Turret) -> matrix[4,4]f32 {
	return linalg.matrix4_translate_f32(turret.position) * linalg.matrix4_from_quaternion(turret.fixed_rotation)
}
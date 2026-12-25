package main

import "core:math/linalg"
import "core:math"
import "core:fmt"

Turret :: struct {
	model    : Model,
	position : [3]f32,
	rotation : quaternion128,
}

turret_init :: proc(turret : ^Turret, allocator := context.allocator) {
	model_init_from_glb(&turret.model, #load("assets/models/turret.glb"), allocator = allocator)

	turret.position = {0.5, 1, 0}
	turret.rotation = euler_degrees_to_quat({0, 90, 0})
}

turret_update :: proc(turret : ^Turret, ctx : Game_Context) {
	lookat_position := player_get_position(ctx.scene_vars.player, ctx.scene_vars.physics)
	to_lookat       := lookat_position - turret.position

	pitch_angle := math.atan2( linalg.length(to_lookat.xz), to_lookat.y)
	yaw_angle   := math.atan2(-to_lookat.z, to_lookat.x)

	model_update_bone_by_name(&turret.model, "head", local_rotation = linalg.quaternion_from_pitch_yaw_roll(
		pitch_angle, 0, 0
	))
	model_update_bone_by_name(&turret.model, "body", local_rotation = linalg.quaternion_from_pitch_yaw_roll(
		0, yaw_angle, 0
	))

    model_calculate_hierachy(&turret.model)
}


turret_destroy :: proc(turret : ^Turret) {
    model_destroy(&turret.model)
}

turret_draw :: proc(turret : ^Turret, renderer : ^Renderer) {
	body_mat := linalg.matrix4_translate_f32(turret.position) * linalg.matrix4_from_quaternion(turret.rotation)
	// renderer_draw_model(renderer, turret.model, body_mat)
	renderer_draw_model(renderer, turret.model, body_mat, wireframe = false, tint = 1)
	renderer_draw_model(renderer, turret.model, body_mat, wireframe = true,  tint = .2)
}
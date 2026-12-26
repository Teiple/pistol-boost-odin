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
	last_fire_time : f32,
	config : struct {
		fire_rate          : f32, 
		fire_angle_degrees : f32,   
	}
}

turret_init :: proc(turret : ^Turret, allocator := context.allocator) {
	model_init_from_glb(&turret.model, #load("assets/models/turret.glb"), allocator = allocator)

	turret.position       = {0.5, 1, 0}
	turret.fixed_rotation = euler_degrees_to_quat({0, 90, 0})

	turret.config = {
		fire_rate          = 4,   
		fire_angle_degrees = 5,
	}
}

turret_update :: proc(turret : ^Turret, ctx : Game_Context, dt : f32) {
	lookat_position  := player_get_position(ctx.scene_vars.player, ctx.scene_vars.physics)
	head_position, _ := model_get_bone_global_transform(turret.model, "head", turret_get_world_matrix(turret))
	to_lookat  := lookat_position - head_position
	
	target_pitch := clamp(math.atan2(linalg.length(to_lookat.xz), to_lookat.y), 0, math.to_radians_f32(120))
	target_yaw   := math.atan2(-to_lookat.z, to_lookat.x)

	turret.aim.pitch = rotate_toward_angle(turret.aim.pitch, target_pitch, 5 * dt)
	turret.aim.yaw   = rotate_toward_angle(turret.aim.yaw  , target_yaw  , 4 * dt)

	if ctx.time.scaled_time > turret.last_fire_time + 1 / turret.config.fire_rate &&
		abs(math.angle_diff(turret.aim.pitch, target_pitch)) < math.to_radians(turret.config.fire_angle_degrees) &&
		abs(math.angle_diff(turret.aim.yaw, target_yaw)) < math.to_radians(turret.config.fire_angle_degrees) {
		
		pos, rot := model_get_bone_global_transform(turret.model, "tip", turret_get_world_matrix(turret))
		debug_draw_push_sphere(
			draw     = debug_draw_current(),
			position = pos + linalg.mul(rot, [3]f32 {0, .09, 0}), 
			radius   = .01,
			color    = hsv(0),
			overlay  = true,
		)

		bullet_group_spawn_or_hit(
	        bullets   = ctx.scene_vars.bullets,
	        position  = pos,
	        direction = linalg.mul(rot, [3]f32 {0, 1, 0}),
	        speed     = 30,
	    )

	    turret.last_fire_time = ctx.time.scaled_time
	}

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
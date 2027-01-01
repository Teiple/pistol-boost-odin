package main

import "core:math/linalg"
import "core:math"
import "core:fmt"
import b3 "vendor:box3d"

Turret :: struct {
	body           : b3.BodyId,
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
	},
	preview        : bool,
}

turret_init :: proc(
	turret           : ^Turret,
	physics          : ^Physics,
	initial_position : [3]f32,
	preview          : bool = false,
	allocator        := context.allocator,
) {
	turret.preview = preview

	// Load turret model
	model_init_from_glb(&turret.model, #load("assets/models/turret.glb"), allocator = allocator)

	turret.position       = initial_position
	turret.fixed_rotation = euler_degrees_to_quat({0, 90, 0})

	turret.config = {
		fire_rate          = 4,   
		fire_angle_degrees = 5,
	}

	if turret.preview do return

	// Create body
	body_def                     := b3.DefaultBodyDef()
	body_def.type                = .staticBody
	body_def.position            = initial_position
	body_def.rotation            = 1 // identity
	body_def.motionLocks.linearZ = true
	body_def.gravityScale        = 1
	body_def.linearDamping       = .25
	body_def.angularDamping      = .25

	turret.body = b3.CreateBody(physics.world, body_def)

	// Add colliders
	@(static, rodata)
	collision_hulls := [?]Collider_Hull_Def {
		{
			center   = {0, 0.7, 0},
			radius   = .3,
		},
		{
			center   = {0, 0.25, 0},
			rotation = {0, 0, 0},
			size     = {.55, .5, .55},
		},
	}

	@(static, rodata)
	hitbox_hulls := [?]Collider_Hull_Def {
		{
			center   = {0, 0.7, 0},
			radius   = .35,
		},
		{
			center   = {0, 0.42, 0},
			rotation = {0, 0, 0},
			size     = {.58, .2, .58}
		},
		{
			center   = {0, .165, 0},
			rotation = {0,  0, 0},
			size     = {.63, .33, .63},
		}
	}

	collider_attach_to_body(turret.body, collision_hulls[:], physics_filter_create(
		collision_layer = { .Enemy_Physics },
		collision_mask  = { .Player_Physics, .Static_World },
	))

	collider_attach_to_body(turret.body, hitbox_hulls[:], physics_filter_create(
		collision_layer = { .Enemy_Hitbox },
		collision_mask  = { .Bullet },
	), is_hitbox = true)
}

turret_update :: proc(turret : ^Turret, ctx : Game_Context, dt : f32) {
	
	head_position, _ := model_get_bone_global_transform(turret.model, "head", turret_get_world_matrix(turret))
	target_pitch : f32 
	target_yaw   : f32 
	has_los      : bool

	aiming : {
		lookat_position : [3]f32

		if turret.preview {
			lookat_position = {10, 10, 10}
		} else {
			lookat_position = player_get_position(ctx.scene_vars.player, ctx.scene_vars.physics)
		}

		to_lookat    := lookat_position - head_position
		target_pitch  = clamp(math.atan2(linalg.length(to_lookat.xz), to_lookat.y), 0, math.to_radians_f32(120))
		target_yaw    = math.atan2(-to_lookat.z, to_lookat.x)

		turret.aim.pitch = rotate_toward_angle(turret.aim.pitch, target_pitch, 5 * dt)
		turret.aim.yaw   = rotate_toward_angle(turret.aim.yaw  , target_yaw  , 4 * dt)		
	}

	sight_check : {
		if turret.preview do break sight_check

		to_player := player_get_position(ctx.scene_vars.player, ctx.scene_vars.physics) - head_position

		res := b3.World_CastRayClosest(
			worldId     = ctx.scene_vars.physics.world,
			origin      = head_position,
			translation = to_player,
			filter      = physics_query_filter_create(
				collision_mask  = { .Static_World },
			),
		)

		has_los = !res.hit
	}

	firing : {
		if turret.preview do break firing

		// Update everyframe since ps needs it
		fire_position, fire_rotation, fire_forward := turret_get_fire_point(turret)
		particle_system_effect_update_transform(
			ps       = ctx.scene_vars.particle_system,
			effect   = .Turret_Muzzle,
			position = fire_position,
			rotation = fire_rotation,
		)

		if !has_los       do break firing

		if ctx.time.scaled_time > turret.last_fire_time + 1 / turret.config.fire_rate &&
			abs(math.angle_diff(turret.aim.pitch, target_pitch)) < math.to_radians(turret.config.fire_angle_degrees) &&
			abs(math.angle_diff(turret.aim.yaw, target_yaw))     < math.to_radians(turret.config.fire_angle_degrees) {
			
			particle_system_effect_play(ctx.scene_vars.particle_system, .Turret_Muzzle)

			bullets_spawn_or_hit(
		        bullets   = ctx.scene_vars.bullets,
		        position  = fire_position,
		        direction = fire_forward,
		        config    = {
		        	speed     = 8,
                    life_time = 5,
		        	visual    = {
			        	length     = .4,
			        	width      = .08,
			        	texture    = .Bullet_01,
		        		hit_effect = .Hit_Energy, 
		        	},
		        }
		    )

		    turret.last_fire_time = ctx.time.scaled_time
		}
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
	renderer_draw_model(renderer, turret.model, body_mat, wireframe = false, tint = .5)
	renderer_draw_model(renderer, turret.model, body_mat, wireframe = true,  tint = .2)
}

turret_get_world_matrix :: proc(turret : ^Turret) -> matrix[4,4]f32 {
	return linalg.matrix4_translate_f32(turret.position) * linalg.matrix4_from_quaternion(turret.fixed_rotation)
}


turret_get_fire_point :: proc(turret : ^Turret) -> (position : [3]f32, rotation : quaternion128, forward : [3]f32) {
	position, rotation = model_get_bone_global_transform(turret.model, "tip", turret_get_world_matrix(turret))
	forward  = linalg.mul(rotation, [3]f32 {0, 1, 0})
	position += forward * .1	
	return
}

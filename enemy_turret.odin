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
	fire : struct {
		count     : int,
		last_time : f32,
	},
	config : struct {
		fire_rate               : f32,
		fire_angle_degrees      : f32,  
		fire_burst_size         : int,  
		projectile_speed        : f32,
		projectile_life_time    : f32,
		track_charge_duration   : f32,  
	},
	fsm     : Fsm(Turret_State_Id, Turret),
	preview : bool,
}

Turret_State_Id :: enum {
	Idle,
	Track,
	Fire,
}

Turret_State         :: Fsm_State(Turret_State_Id, Turret)
Turret_State_Machine :: Fsm(Turret_State_Id, Turret)

@(rodata)
turret_states : [Turret_State_Id]Turret_State = { 
	.Idle  = {

	},
	.Track = {
		update = proc(unit : ^Turret, ctx: Game_Context, dt: f32) -> Maybe(Turret_State_Id) {
			head_position, _ := model_get_bone_global_transform(
				model        =  unit.model,
				bone_name    = "head",
				world_matrix = turret_get_world_matrix(unit),
			)

			target_pitch, target_yaw : f32
			lookat_position : [3]f32

			aiming : {

				if unit.preview {
					lookat_position = {10, 10, 10}
				} else {
					fire_position, _, _ := turret_get_fire_point(unit)

					predicted_position, _ := turret_resolve_predictive_aim(
						from_position   = head_position,
						target_position = player_get_position(
							ctx.scene_vars.player,
							ctx.scene_vars.physics,
						),
						target_velocity = player_get_velocity(
							ctx.scene_vars.player,
							ctx.scene_vars.physics,
						),
						target_grounded  = ctx.scene_vars.player.is_grounded,
						projectile_speed = unit.config.projectile_speed,
						max_distance     = unit.config.projectile_speed * unit.config.projectile_life_time,
						gravity          = ctx.scene_vars.physics.gravity.direction * ctx.scene_vars.physics.gravity.strength,
						muzzle_offset    = linalg.length(fire_position - head_position),
						linear_damping   = player_get_linear_damping(
							ctx.scene_vars.player,
							ctx.scene_vars.physics,
						),
					)

					lookat_position = predicted_position
				}

				to_lookat := lookat_position - head_position
				
				target_pitch = clamp(math.atan2(linalg.length(to_lookat.xz), to_lookat.y), 0, math.to_radians_f32(120))
				target_yaw   = math.atan2(-to_lookat.z, to_lookat.x)

				unit.aim.pitch = rotate_toward_angle(unit.aim.pitch, target_pitch, 6 * dt)
				unit.aim.yaw   = rotate_toward_angle(unit.aim.yaw  , target_yaw  , 3 * dt)
			
				turret_apply_aim_to_bones(unit)

				if ctx.scene_vars.debug_control != nil && ctx.scene_vars.debug_control.active.ai_aiming {
					fire_position, _, fire_forward := turret_get_fire_point(unit)
					// Ensure that the yellow line pass through the green marker, if not then the muzzle if not align with the head,
					// and can cause some issues
					debug_draw_push_marker(debug_draw_current(), lookat_position, hsv(120), half_size = 0.2, overlay = true)
					debug_draw_push_line(debug_draw_current(), head_position, lookat_position, hsv(0), overlay = true)
					debug_draw_push_line(debug_draw_current(), fire_position, fire_position + fire_forward * 15, hsv(60), overlay = true)
				}
			}
		
			sight_check: {

				to_player := player_get_position(
						player  = ctx.scene_vars.player,
						physics = ctx.scene_vars.physics,
					) - head_position

				res := b3.World_CastRayClosest(
					worldId     = ctx.scene_vars.physics.world,
					origin      = head_position,
					translation = to_player,
					filter      = physics_query_filter_create(
						collision_mask  = { .Static_World },
					),
				)

				has_los       := !res.hit
				track_charged := unit.fsm.state_time >= unit.config.track_charge_duration
				in_fire_angle :=
					abs(math.angle_diff(unit.aim.pitch, target_pitch)) < math.to_radians(unit.config.fire_angle_degrees) &&
					abs(math.angle_diff(unit.aim.yaw,   target_yaw))   < math.to_radians(unit.config.fire_angle_degrees)

				if has_los && track_charged && in_fire_angle {
					return .Fire
				}

				return nil
			}
		},
	},
	.Fire  = {
		enter  = proc(unit : ^Turret, ctx : Game_Context) {
			// The first shot has to be fired here, since update won't run until the next frame
			// which can cause predicted aiming result to be stale
			unit.fire.count = 0
			turret_fire(unit, ctx)
		},
		update = proc(unit : ^Turret, ctx : Game_Context, dt: f32) -> Maybe(Turret_State_Id) {

			if unit.fire.count >= unit.config.fire_burst_size {
				return .Track
			}
			
			if ctx.time.scaled_time < unit.fire.last_time + 1 / unit.config.fire_rate {
				return nil
			}
			
			turret_fire(unit, ctx)

			return nil
		},
	},
}

turret_fire:: proc(turret : ^Turret, ctx : Game_Context) {
	particle_system_effect_play(ctx.scene_vars.particle_system, .Turret_Muzzle)
			
	fire_position, fire_rotation, fire_forward := turret_get_fire_point(turret)

	bullets_spawn_or_hit(
        bullets   = ctx.scene_vars.bullets,
        position  = fire_position,
        direction = fire_forward,
        config    = {
        	speed     = turret.config.projectile_speed,
            life_time = turret.config.projectile_life_time,
        	visual    = {
	        	length     = .4,
	        	width      = .08,
	        	texture    = .Bullet_01,
        		hit_effect = .Hit_Energy, 
        	},
        }
    )

   	turret.fire.last_time  = ctx.time.scaled_time
	turret.fire.count     += 1
}


turret_init :: proc(
	turret           : ^Turret,
	ctx              : Game_Context,
	initial_position : [3]f32,
	preview          : bool = false,
	allocator        : = context.allocator,
) {
	turret.preview = preview

	// Load turret model
	model_init_from_glb(&turret.model, #load("assets/models/turret.glb"), allocator = allocator)

	turret.position       = initial_position
	turret.fixed_rotation = euler_degrees_to_quat({0, 90, 0})
	turret.aim = {
		pitch = math.to_radians_f32( 90), 
		yaw   = math.to_radians_f32(-90),
	}
	turret_apply_aim_to_bones(turret)

	turret.config = {
		fire_rate               = 4,   
		fire_angle_degrees      = .05,
		fire_burst_size         = 3,
		track_charge_duration   = .5,
		projectile_speed        = 12,
		projectile_life_time    = 5,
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

	turret.body = b3.CreateBody(ctx.scene_vars.physics.world, body_def)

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

	// State machine
	fsm_init(
		fsm           = &turret.fsm,
		unit          = turret,
		states        = &turret_states,
		ctx           = ctx,
		initial_state = .Track,
	)
}

turret_update :: proc(turret : ^Turret, ctx : Game_Context, dt : f32) {
	always_update : {
		// Update everyframe since our muzzle effect needs it
		fire_position, fire_rotation, fire_forward := turret_get_fire_point(turret)
		particle_system_effect_update_transform(
			ps       = ctx.scene_vars.particle_system,
			effect   = .Turret_Muzzle,
			position = fire_position,
			rotation = fire_rotation,
		)
	}

	fsm_update(
		fsm  = &turret.fsm, 
		unit = turret,
		ctx  = ctx,
		dt   = dt,
	)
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

turret_apply_aim_to_bones :: proc(turret : ^Turret) {
	model_update_bone_by_name(&turret.model, "head", local_rotation = linalg.quaternion_from_pitch_yaw_roll(
		turret.aim.pitch, 0, 0
	))
	model_update_bone_by_name(&turret.model, "body", local_rotation = linalg.quaternion_from_pitch_yaw_roll(
		0, turret.aim.yaw, 0
	))

    model_calculate_hierachy(&turret.model)
}


// llm code
turret_resolve_predictive_aim :: proc(
	from_position    : [3]f32,
	target_position  : [3]f32,
	target_velocity  : [3]f32,
	target_grounded  : bool,
	projectile_speed : f32,
	max_distance     : f32,
	gravity          : [3]f32,
	muzzle_offset    : f32 = 0,
	linear_damping   : f32 = 0,
) -> (predicted_position : [3]f32, interceptable : bool) {
	max_prediction_time  :: 5.0
	root_search_steps    :: 24
	bisection_iterations :: 8
	root_value_tolerance :: 0.0001

	// llm told me that this is an appriximate of box 3d linear drag
	target_displacement :: proc(velocity, gravity : [3]f32, damping, time : f32) -> [3]f32 {
		if damping <= 1e-5 {
			return velocity * time + 0.5 * gravity * time * time
		}
		terminal_velocity := gravity / damping
		return terminal_velocity * time + ((velocity - terminal_velocity) / damping) * (1.0 - math.exp(-damping * time))
	}

	relative_position := target_position - from_position
	if linalg.length2(relative_position) <= muzzle_offset * muzzle_offset {
		return target_position, false
	}

	effective_gravity := target_grounded ? [3]f32{0, 0, 0} : gravity
	velocity          := target_velocity

	max_t := min(max_prediction_time, max_distance / projectile_speed)
	t     := f32(-1.0)

	if target_grounded && linear_damping <= 1e-5 {
		a := linalg.length2(velocity) - projectile_speed * projectile_speed
		b := 2.0 * (linalg.dot(relative_position, velocity) - muzzle_offset * projectile_speed)
		c := linalg.length2(relative_position) - muzzle_offset * muzzle_offset

		if abs(a) < 1e-5 {
			if abs(b) >= 1e-5 && -c / b > 0 {
				t = -c / b
			}
		} else {
			discriminant := b * b - 4.0 * a * c
			if discriminant >= 0 {
				sqrt_discriminant := math.sqrt(discriminant)
				root_1 := (-b - sqrt_discriminant) / (2.0 * a)
				root_2 := (-b + sqrt_discriminant) / (2.0 * a)
				if root_1 > 0 do t = root_1
				if root_2 > 0 && (t < 0 || root_2 < t) do t = root_2
			}
		}
	} else {
		eval :: proc(relative_position, velocity, gravity : [3]f32, speed, muzzle_offset, damping, time : f32) -> f32 {
			offset := relative_position + target_displacement(velocity, gravity, damping, time)
			return linalg.length(offset) - (muzzle_offset + speed * time)
		}

		step       := max_t / root_search_steps
		prev_t     := f32(0)
		prev_value := linalg.length(relative_position) - muzzle_offset

		for i in 1..=root_search_steps {
			current_t     := step * f32(i)
			current_value := eval(relative_position, velocity, effective_gravity, projectile_speed, muzzle_offset, linear_damping, current_t)

			if current_value <= 0 && prev_value >= 0 {
				low, high := prev_t, current_t
				low_value := prev_value
				for _ in 0..<bisection_iterations {
					mid       := (low + high) * 0.5
					mid_value := eval(relative_position, velocity, effective_gravity, projectile_speed, muzzle_offset, linear_damping, mid)
					if abs(mid_value) <= root_value_tolerance {
						low, high = mid, mid
						break
					}
					if (mid_value > 0) == (low_value > 0) {
						low, low_value = mid, mid_value
					} else {
						high = mid
					}
				}
				t = (low + high) * 0.5
				break
			}
			prev_t, prev_value = current_t, current_value
		}
	}

	if t < 0 || t > max_t {
		return target_position, false
	}

	predicted_position = target_position + target_displacement(velocity, effective_gravity, linear_damping, t)
	return predicted_position, true
}
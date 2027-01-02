package main

import b3 "vendor:box3d"
import "core:math"
import "core:math/linalg"
import "core:slice"

Player_Fire_Mode :: enum {
	Primary,
	Secondary,
}

Player :: struct {
    model : Model,
    visual_offset : struct {
        position : [3]f32,
        rotation : quaternion128,
    },
    recoil_pivot   : [3]f32,
    body           : b3.BodyId,
	animation_play : Model_Animation_Play,
	
	visual_interpolation_index : int, 

	last_aim_vector : [3]f32,

	is_grounded : bool,
}

player_init :: proc(
	player: ^Player,
	physics : ^Physics,
	position: [3]f32,
	allocator := context.allocator
) {
	model_init_from_glb(&player.model, #load("assets/models/pistol.glb"), allocator = allocator)
	
	player.visual_offset.position = {0.030, -0.039, 0}
	player.visual_offset.rotation = euler_degrees_to_quat({0, 90, 0})
	player.recoil_pivot           = {-0.023, 0.001, 0}

	body_def                     := b3.DefaultBodyDef()
	body_def.type                = .dynamicBody
	body_def.position            = position
	body_def.rotation            = 1 // identity
	body_def.motionLocks.linearZ = true
	body_def.gravityScale        = 1
	body_def.linearDamping       = .25
	body_def.angularDamping      = .25

	player.body = b3.CreateBody(physics.world, body_def)

	@(static, rodata)
	collision_hulls := [?]Collider_Hull_Def {
		Collider_Box_Def {
			size     = {0.191, 0.060, 0.034},
			center   = {0.033, 0.001, 0},
			rotation = {0, 0, 0},
		},
		Collider_Box_Def {
			size     = {0.065, 0.106, 0.032},
			center   = {-0.024, -0.070, 0},
			rotation = {0, 0, -12.086},
		},
	}

	@(static, rodata) // NOTE: the same as collision hulls
	hitbox_hulls := [?]Collider_Hull_Def {
		Collider_Box_Def {
			size     = {0.191, 0.060, 0.034},
			center   = {0.033, 0.001, 0},
			rotation = {0, 0, 0},
		},
		Collider_Box_Def {
			size     = {0.065, 0.106, 0.032},
			center   = {-0.024, -0.070, 0},
			rotation = {0, 0, -12.086},
		},
	}

	collider_attach_to_body(player.body, collision_hulls[:], physics_filter_create(
		collision_layer = { .Player_Physics },
		collision_mask  = { .Enemy_Physics, .Static_World },
	))

	collider_attach_to_body(player.body, hitbox_hulls[:], physics_filter_create(
		collision_layer = { .Player_Hitbox },
		collision_mask  = { .Bullet },
	), is_hitbox = true)

	player.visual_interpolation_index = physics_add_interpolatable_body(
		physics, player.body
	)
}

player_destroy :: proc(player: ^Player) {
	model_destroy(&player.model)
}

Player_Context :: struct {
	camera   : ^Camera,
	viewport : ^Viewport,
	audio    : ^Audio,
	physics  : ^Physics,
	mouse    : struct {
		position  : [2]f32,
		primary   : Mouse_Button_State,
		secondary : Mouse_Button_State,
	},
	locked : bool,
}

player_update :: proc(
	player   : ^Player,
	ctx      : Player_Context,
	dt       : f32,
) -> (fired : bool, fire_mode : Player_Fire_Mode)  {
	model_update_animation_play(&player.model, &player.animation_play, dt)

	if ctx.locked {
		target_pos := b3.Body_GetPosition(player.body) + player.last_aim_vector
		player_update_aim(player, target_pos)
		return
	} else {
		target_pos := viewport_get_mouse_world_position_on_zplane(
			viewport       = ctx.viewport,
			camera         = ctx.camera,
			mouse_position = ctx.mouse.position
		)
		player_update_aim(player, target_pos)
		player.last_aim_vector = target_pos - b3.Body_GetPosition(player.body)
	}

	if ctx.mouse.primary == .Pressed {
		recoil_point := b3.Body_GetWorldPoint(player.body, player.recoil_pivot)
		recoil_dir   := b3.Body_GetWorldVector(player.body, {-1, 0, 0})
		b3.Body_ApplyLinearImpulse(player.body, recoil_dir * 3, recoil_point, true)

		// Try not to spook the audience
		// audio_play_sound(ctx.audio, .Fire_Primary)
		model_play_animation(&player.model, &player.animation_play, "fire", .Once) 

		return true, .Primary
	} else if ctx.mouse.secondary == .Pressed {
		recoil_point := b3.Body_GetWorldPoint(player.body, player.recoil_pivot)
		recoil_dir   := b3.Body_GetWorldVector(player.body, {-1, 0, 0})
		b3.Body_ApplyLinearImpulse(player.body, recoil_dir * 5, recoil_point, true)

		// Try not to spook the audience
		// audio_play_sound(ctx.audio, .Fire_Secondary)
		model_play_animation(&player.model, &player.animation_play, "fire", .Once)

		return true, .Secondary
	}

	return
}

player_check_collision_at_muzzle :: proc(player : ^Player, physics : ^Physics) -> b3.RayResult {
	position, _, right  := player_get_fire_point(player)
	safe_inner_point := position - right * .05
	/*debug_draw_push_marker(
		draw     = debug_draw_current(),
		position = safe_inner_point,
		color    = hsv(200),
	)*/
	return b3.World_CastRayClosest(
		worldId     = physics.world,
		origin      = safe_inner_point,
		translation = position - safe_inner_point,
		filter      = bullet_get_hit_query_filter(),
	)
}

player_update_aim :: proc(
	player          : ^Player,
	target_pos      : [3]f32,
	max_turn_speed  : f32 = 25.0,
	turn_multiplier : f32 = 1.0,
) {
	player_pos := b3.Body_GetPosition(player.body)
	look_vec   := target_pos - player_pos
	look_vec.z  = 0

	if linalg.length2(look_vec) < 1e-4 {
		return
	}

	z_axis := [3]f32{0, 0, look_vec.x < 0 ? -1 : 1}
	x_axis := linalg.normalize(look_vec)
	y_axis := linalg.normalize(linalg.cross(z_axis, x_axis))
	
	basis  := matrix[3, 3]f32{
		x_axis.x, y_axis.x, z_axis.x,
		x_axis.y, y_axis.y, z_axis.y,
		x_axis.z, y_axis.z, z_axis.z,
	}

	target_quat  := linalg.quaternion_from_matrix3(basis)
	current_quat := b3.Body_GetRotation(player.body)

	diff_quat    := target_quat * linalg.quaternion_inverse(current_quat)
	angle, axis  := linalg.angle_axis_from_quaternion(diff_quat)

	if angle > math.PI {
		angle -= math.TAU
	}

	target_angular_velocity   := axis * angle * max_turn_speed
	target_angular_velocity.z *= turn_multiplier

	b3.Body_SetAngularVelocity(player.body, target_angular_velocity)
}

player_draw :: proc(player: ^Player, physics : ^Physics, renderer : ^Renderer) {
	apply_position, apply_rotation := physics_get_interpolated_transform(
		physics,
		player.visual_interpolation_index
	)

	body_mat   := linalg.matrix4_translate_f32(apply_position) * linalg.matrix4_from_quaternion(apply_rotation)
	visual_mat := linalg.matrix4_translate_f32(player.visual_offset.position) * linalg.matrix4_from_quaternion(player.visual_offset.rotation)
	final_mat  := body_mat * visual_mat

    renderer_draw_model(renderer, player.model, final_mat, tint = .8)
    renderer_draw_model(renderer, player.model, final_mat, wireframe = true, tint = .5)

    // debug_draw_push_marker(draw = debug_draw_current(), position = player_get_position(player, physics), color = hsv(30), overlay = true)

    /*pos, right := player_get_fire_point(player)
    body_pos, body_rot := expand_values(b3.Body_GetTransform(player.body))
    for hb in player.hit_boxes {
	    debug_draw_push_wire_box(
	    	draw      = debug_draw_current(),
	    	half_size = hb.size * .5,
	    	position  = body_pos + linalg.mul(body_rot, hb.position),
	    	rotation  = body_rot * hb.rotation,
	    	color     = hsv(200),
	    )
    }*/
}

player_get_interpolated_transform :: proc(player: ^Player, physics : ^Physics) -> (position : [3]f32, rotation : quaternion128) {
	return physics_get_interpolated_transform(physics, player.visual_interpolation_index)
}

player_get_interpolated_position :: proc(player: ^Player, physics : ^Physics) -> (position : [3]f32) {
	position, _ = physics_get_interpolated_transform(physics, player.visual_interpolation_index)
	return
}

player_get_fire_point :: proc(player: ^Player) -> (position : [3]f32, rotation : quaternion128, direction : [3]f32) {
	pos, quat  := expand_values(b3.Body_GetTransform(player.body))	
	pos   += linalg.mul(quat, [3]f32{.15, .005, 0})
	right := linalg.mul(quat, [3]f32{1, 0, 0})
	return pos, quat, right
}

player_get_interpolated_fire_point :: proc(player: ^Player, physics : ^Physics) -> (position : [3]f32, rotation : quaternion128, direction : [3]f32) {
	pos, quat := player_get_interpolated_transform(player, physics)
	pos   += linalg.mul(quat, [3]f32{.15, .005, 0})
	right := linalg.mul(quat, [3]f32{1, 0, 0})
	return pos, quat, right
}

player_get_transform :: proc(player: ^Player, physics : ^Physics) -> (position : [3]f32, rotation : quaternion128) {
	return expand_values(b3.Body_GetTransform(player.body))
}

player_get_position :: proc(player: ^Player, physics : ^Physics) -> (position : [3]f32) {
	return b3.Body_GetPosition(player.body)
}

player_get_velocity :: proc(player: ^Player, physics : ^Physics) -> (velocity : [3]f32) {
	return b3.Body_GetLinearVelocity(player.body)
}

player_get_linear_damping :: proc(player: ^Player, physics : ^Physics) -> f32 {
	return b3.Body_GetLinearDamping(player.body)
}

player_physics_update :: proc(player: ^Player, physics : ^Physics, dt : f32) {
	player.is_grounded = player_fetch_grounded_state(player, physics)
}

// TODO: move to physics update
player_fetch_grounded_state :: proc(player : ^Player, physics : ^Physics) -> bool {
 	contact_buffer : [8]b3.ContactData
	contact_count  := b3.Body_GetContactData(player.body, raw_data(contact_buffer[:]), len(contact_buffer))
	
	if contact_count == 0 do return false

	for &contact in contact_buffer[:contact_count] {
		player_is_a  := b3.Shape_GetBody(contact.shapeIdA) == player.body
		other_filter := transmute(Physics_Mask)(b3.Shape_GetFilter(player_is_a ? contact.shapeIdB : contact.shapeIdA).categoryBits)

		if .Static_World not_in other_filter do continue

		// manifold from body_a -> body_b 
		for &manifold in contact.manifolds[:contact.manifoldCount] {
			static_world_to_player := player_is_a ? -manifold.normal : manifold.normal
			if linalg.dot(static_world_to_player, -physics.gravity.direction) < .5 do continue

			// box3d uses speculative collision, these manifolds may not actually happened yet
			// we need to check if any point actually having forces or overlap
			for &point in manifold.points[:manifold.pointCount] {
				if point.totalNormalImpulse > 0 || point.separation < 0.005 {
					return true
				}
			}
		}
	}

	return false
}


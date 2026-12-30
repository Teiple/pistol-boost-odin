package main

import b3 "vendor:box3d"
import linalg "core:math/linalg" 

PHYSICS_TICK_RATE     :: 50.0
PHYSICS_DT            :: 1.0 / PHYSICS_TICK_RATE
PHYSICS_MAX_ACC_TICKS :: 8
PHYSICS_GRAVITY       :: -10

Physics_Layer :: enum u64 {
	Static_World,
	Player_Physics,
	Enemy_Physics,
	Player_Hitbox,
	Enemy_Hitbox,
	Bullet,
}

Physics_Mask :: bit_set[Physics_Layer; u64]

ALL_PHYSICS_LAYERS :: ~Physics_Mask{}

physics_query_filter_create :: proc(
	collision_layer : Physics_Mask = ALL_PHYSICS_LAYERS,
	collision_mask  : Physics_Mask = ALL_PHYSICS_LAYERS,
) -> b3.QueryFilter {
	return {
		categoryBits = transmute(u64)collision_layer,
		maskBits     = transmute(u64)collision_mask,
	}
}

physics_filter_create :: proc(
	collision_layer : Physics_Mask = ALL_PHYSICS_LAYERS,
	collision_mask  : Physics_Mask = ALL_PHYSICS_LAYERS,
	group_index: i32 = 0,
) -> b3.Filter {
	return {
		categoryBits = transmute(u64)collision_layer,
		maskBits     = transmute(u64)collision_mask,
		groupIndex   = group_index,
	}
}

Physics :: struct {
	world           : b3.WorldId,
	accumulator     : f32,
	interpolatables : [dynamic]Physics_Interpolatable, 
	b3_debug_draw   : b3.DebugDraw,
}

physics_init :: proc(physics: ^Physics, allocator := context.allocator) {
	world_def                  := b3.DefaultWorldDef()
	world_def.gravity           = {0, PHYSICS_GRAVITY, 0}
	world_def.createDebugShape  = b3_create_debug_shape
	world_def.destroyDebugShape = b3_destroy_debug_shape
	
	physics.world           = b3.CreateWorld(world_def)
	physics.accumulator     = 0
	physics.interpolatables = make(
		[dynamic]Physics_Interpolatable,
		len = 0,
		cap = 10,
		allocator = allocator
	)

	// enable box3d debug draw and redirect draw calls to our debug draw
	physics.b3_debug_draw               = b3.DefaultDebugDraw()
	physics.b3_debug_draw.drawShapes    = true
	physics.b3_debug_draw.DrawShapeFcn  = b3_draw_shape
	physics.b3_debug_draw.ctx           = debug_draw_current()
}

physics_draw_b3_debug_draw :: proc(physics: ^Physics) {
	b3.World_Draw(physics.world, &physics.b3_debug_draw, transmute(u64)ALL_PHYSICS_LAYERS)
}

physics_add_interpolatable_body :: proc(physics : ^Physics, body : b3.BodyId) -> (interpolatable_index : int) {
	append(
		&physics.interpolatables,
		{
			body_id           = body,
			previous_position = b3.Body_GetPosition(body), 
			previous_rotation = b3.Body_GetRotation(body), 
		}
	)
	return len(physics.interpolatables) - 1
}

// For teleportion or transform after created
physics_force_update_interpolatable_body :: proc(physics : ^Physics, interpolatable_index : int) {
	interpolatable := &physics.interpolatables[interpolatable_index]
	interpolatable.previous_position = b3.Body_GetPosition(interpolatable.body_id)
	interpolatable.previous_rotation = b3.Body_GetRotation(interpolatable.body_id)
}

physics_destroy :: proc(physics: ^Physics) {
	b3.DestroyWorld(physics.world)
	delete(physics.interpolatables)
}

Physics_Interpolatable :: struct {
	body_id           : b3.BodyId,
	previous_rotation : quaternion128,
	previous_position : [3]f32,
}

physics_update_3d :: proc(physics: ^Physics, dt: f32) {
	physics.accumulator += dt
    // Prevent spiral of death where a lag spike causes a huge dt
    // which in turn causes a bunch of physics ticks to simulate
    // which cause more lag
    physics.accumulator  = min(physics.accumulator, PHYSICS_MAX_ACC_TICKS * PHYSICS_DT)

    handle_contact :: proc(body : b3.BodyId) {
     	contact_buffer : [8]b3.ContactData
    	contact_count  := b3.Body_GetContactData(body, raw_data(contact_buffer[:]), len(contact_buffer))
    	
    	if contact_count == 0 do return

    	contacts := contact_buffer[:contact_count]
    	for &contact in contacts {
    		body_a := b3.Shape_GetBody(contact.shapeIdA)
    		body_b := b3.Shape_GetBody(contact.shapeIdB)
    		
    		player_is_a  := body_a == player.body
    		other_filter := transmute(Physics_Mask)b3.Shape_GetFilter(player_is_a ? body_b : body_a)

    		if .Static_World not_in other_filter do continue

    		// manifold from body_a -> body_b 
    		for &manifold in contact.manifolds[:contact.manifolds] {
    			if linalg.dot(manifold.normal, {0, 1, 0}) > 0 {
    				
    			}

    			for &point in manifold.points[:manifold.pointCount]
    			b3.Manifold
    		}
    	}
    }

    // Simulate passed ticks
	for physics.accumulator - PHYSICS_DT >= PHYSICS_DT {
		b3.World_Step(
            physics.world,
            timeStep     = PHYSICS_DT,
            subStepCount = 4,
        )
		physics.accumulator -= PHYSICS_DT
	}
	if physics.accumulator >= PHYSICS_DT {
		for &interpolatable in physics.interpolatables {
			interpolatable.previous_position = b3.Body_GetPosition(interpolatable.body_id) 
			interpolatable.previous_rotation = b3.Body_GetRotation(interpolatable.body_id) 
		}

		b3.World_Step(
            physics.world,
            timeStep     = PHYSICS_DT,
            subStepCount = 4,
        )
		physics.accumulator -= PHYSICS_DT
	}
}

physics_get_interpolated_transform :: proc(
	physics: ^Physics,
	interpolation_index : int
) -> (
	position : [3]f32,
	rotation : quaternion128,
) {
	// the left over after a physic update
	alpha := physics.accumulator / PHYSICS_DT

	interpolatable := physics.interpolatables[interpolation_index]
	position = linalg.lerp(
		interpolatable.previous_position,
		b3.Body_GetPosition(interpolatable.body_id),
		alpha,
	)
	rotation = linalg.quaternion_nlerp(
		interpolatable.previous_rotation,
		b3.Body_GetRotation(interpolatable.body_id),
		alpha,
	)
	return
}

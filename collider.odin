package main

import b3 "vendor:box3d"

Collider_Hull_Def :: union {
	Collider_Box_Def,
	Collider_Sphere_Def,
}

Collider_Box_Def :: struct {
	center   : [3]f32,
	size     : [3]f32,
	rotation : [3]f32,
}

Collider_Sphere_Def :: struct {
	center   : [3]f32,
	radius   : f32,
}

collider_attach_to_body :: proc(body : b3.BodyId, hulls : []Collider_Hull_Def, filter : b3.Filter, is_hitbox := false) {
	for hull in hulls {
		shape_def                       := b3.DefaultShapeDef()
		shape_def.baseMaterial.friction  = 0.5
		shape_def.isSensor               = is_hitbox
		shape_def.density                = is_hitbox ? 0 : 1100 // sensors also contribute to the mass for some reasons
		shape_def.filter                 = filter

		switch variant in hull {
		case Collider_Box_Def:
			// box hull is stack allocated and don't need to be destroyed
			box_hull := b3.MakeBoxHull(expand_values(variant.size * .5))
			_ = b3.CreateTransformedHullShape(
				bodyId    = body,
				def       = shape_def,
				hull      = &box_hull.base,
				scale     = 1,
				transform = {
					p = variant.center,
					q = euler_degrees_to_quat(variant.rotation),
				},
			)
		case Collider_Sphere_Def:
			_ = b3.CreateSphereShape(
				bodyId    = body,
				def       = shape_def,
				sphere    = &{
					center    = variant.center,
					radius    = variant.radius,
				},
			)
		}
	}
}

collider_push_debug_definitions :: proc(hulls : []Collider_Hull_Def, color : [4]f32, overlay := false) {
	for hull in hulls {
		switch variant in hull {
		case Collider_Box_Def:
			debug_draw_push_wire_box(
				draw      = debug_draw_current(),
				half_size = variant.size * .5, 
				position  = variant.center,
				rotation  = euler_degrees_to_quat(variant.rotation), 
				color     = color,
				overlay   = overlay,
			)
		case Collider_Sphere_Def:
			debug_draw_push_wire_sphere(
				draw     = debug_draw_current(),
				position = variant.center,
				radius   = variant.radius, 
				color    = color,
				overlay  = overlay,
			)
		}
	}
}
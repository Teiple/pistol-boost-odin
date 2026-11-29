package main

import b3 "vendor:box3d"
import linalg "core:math/linalg"

Arena_Geometry :: struct {
    position : [3]f32,
    mesh     : Mesh,
}

Arena :: struct {
	body       : b3.BodyId,
    geometries : [dynamic]Arena_Geometry
}

arena_init :: proc(arena: ^Arena, physics: ^Physics, platforms: []Platform, allocator := context.allocator) {
    arena.geometries = make([dynamic]Arena_Geometry, allocator = allocator)

	body_def         := b3.DefaultBodyDef()
	body_def.type     = .staticBody
	body_def.position = {0, 0, 0}
	arena.body        = b3.CreateBody(physics.world, body_def)

	for &p in platforms {
		half_size := p.size * 0.5
		
		hull_data      : ^b3.HullData
		
		switch &variant in p.variant {
		case Platform_Box: 
			points := box_unit_points(half_size, half_size)
			hull_data  = b3.CreateHull(
				points         = raw_data(points[:]),
				pointCount     = 8, 
				maxVertexCount = 8,
			)
		case Platform_Slope:
			points := slope_unit_points(variant.corner, p.size)
			hull_data  = b3.CreateHull(
				points         = raw_data(points[:]),
				pointCount     = 6, 
				maxVertexCount = 6,
			)
		}
		shape_def := b3.DefaultShapeDef()
		shape_def.baseMaterial.friction = 0.6
		shape_def.baseMaterial.restitution = 0.2
		shape_def.filter = physics_filter_create(
            {.Static_World},
            {.Player_Physics, .Enemy_Physics},
        )

		_ = b3.CreateTransformedHullShape(
            bodyId      = arena.body,
			def         = shape_def,
			hull        = hull_data,
			transform   = {p = p.origin, q = 1},
			scale       = {1, 1, 1},
		)
		
		// Create meshes
		switch &variant in p.variant {
        case Platform_Box:
        	append(&arena.geometries, {
	            position = p.origin,
	            mesh     = mesh_create_box(
	            	half_size = half_size,
	            	offset    = half_size,
	            	color     = 1,
	            )
	        })
        case Platform_Slope:
        	append(&arena.geometries, {
	            position = p.origin,
	            mesh     = mesh_create_slope(
	            	corner = variant.corner,
	            	size   = p.size,
	            	color  = 1,
	            )
	        })
        }
        
	}
}

arena_destroy :: proc(arena: ^Arena) {
    for &geometry in arena.geometries {
        mesh_destroy(&geometry.mesh)
    }
    delete(arena.geometries)
    b3.DestroyBody(arena.body)
}

arena_draw_3d :: proc(arena: ^Arena, renderer : ^Renderer) {
    for &geometry in arena.geometries {
        renderer_draw_mesh(renderer, &geometry.mesh, geometry.position, 1)
    }
}
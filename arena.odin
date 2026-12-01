package main

import b3 "vendor:box3d"
import linalg "core:math/linalg"

Arena_Geometry :: struct {
    position : [3]f32,
    mesh     : Mesh,
}

Arena :: struct {
    geometries : [dynamic]Arena_Geometry,
    
    player_spawn_position : [3]f32,
	
	body : b3.BodyId,
}

arena_init :: proc(arena: ^Arena, physics: ^Physics, allocator := context.allocator) {
   	map_save, loaded := editor_load_map_save(allocator = allocator)
    if !loaded {
    	panic("Cannot load map!")
    }
    defer editor_unload_map_save(&map_save, allocator = allocator)

    arena.geometries = make([dynamic]Arena_Geometry, allocator = allocator)

	body_def         := b3.DefaultBodyDef()
	body_def.type     = .staticBody
	body_def.position = {0, 0, 0}
	arena.body        = b3.CreateBody(physics.world, body_def)

	for &brush_save in map_save.brushes {
		brush := brush_from_save(brush_save)

		half_size := brush.size * 0.5
		
		hull : ^b3.HullData
		defer if hull != nil {
			b3.DestroyHull(hull)
		}
		
		switch &variant in brush.variant {
		case Brush_Box: 
			points := box_unit_points(half_size, half_size)
			hull    = b3.CreateHull(
				points         = raw_data(points[:]),
				pointCount     = 8, 
				maxVertexCount = 8,
			)
		case Brush_Slope:
			points := slope_unit_points(variant.corner, brush.size)
			hull    = b3.CreateHull(
				points         = raw_data(points[:]),
				pointCount     = 6, 
				maxVertexCount = 6,
			)
		case Brush_Spawner:
			if variant.actor == .Player {
				arena.player_spawn_position = brush.origin
			}
			continue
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
			hull        = hull,
			transform   = {p = brush.origin, q = 1},
			scale       = {1, 1, 1},
		)
		
		// Create meshes
		switch &variant in brush.variant {
        case Brush_Box:
        	append(&arena.geometries, {
	            position = brush.origin,
	            mesh     = mesh_create_box(
	            	half_size = half_size,
	            	offset    = half_size,
	            	color     = 1,
	            )
	        })
        case Brush_Slope:
        	append(&arena.geometries, {
	            position = brush.origin,
	            mesh     = mesh_create_slope(
	            	corner = variant.corner,
	            	size   = brush.size,
	            	color  = 1,
	            )
	        })
        case Brush_Spawner:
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
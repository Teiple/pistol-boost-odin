package main

import "core:slice"
import sg "thirdparty/sokol-odin/sokol/gfx"

// NOTE: this must match attribute declartion on renderer's pipeline
Vertex :: struct {
	position : [3]f32,
	color    : [4]f32,
	uv       : [2]f32,
}

Mesh_Data :: struct {
    vertices     : []Vertex,
    indices      : []u16,
}

Mesh :: struct {
	bindings    : sg.Bindings,
	index_count : i32,
}

mesh_create_from_data :: proc(data : Mesh_Data) -> (mesh : Mesh)  {
    vertices := data.vertices
    indices  := data.indices

    mesh.bindings.vertex_buffers[0] = sg.make_buffer({
		data = { ptr = raw_data(vertices), size = cast(uint)slice.size(vertices)}
	})
	mesh.bindings.index_buffer = sg.make_buffer({
        usage = { index_buffer = true }, 
		data  = { ptr = raw_data(indices), size = cast(uint)slice.size(indices)}
	})
	mesh.index_count = cast(i32)len(indices)

    // default views and sample bindings
    mesh.bindings.views[0] = sg.make_view({
        texture = {
            image = sg_placeholder_image,
        }
    })
    mesh.bindings.samplers[0] = sg.make_sampler({})

    return mesh
}

mesh_create_box :: proc(half_size : [3]f32, color : [4]f32, offset : [3]f32 = 0) -> Mesh {
	// cube vertex buffer
    vertices : []Vertex = {
        { position = {-1.0, -1.0, -1.0}, uv = { 0, 0 }},  
        { position = { 1.0, -1.0, -1.0}, uv = { 1, 0 }},  
        { position = { 1.0,  1.0, -1.0}, uv = { 1, 1 }},  
        { position = {-1.0,  1.0, -1.0}, uv = { 0, 1 }},  
        { position = {-1.0, -1.0,  1.0}, uv = { 0, 0 }},  
        { position = { 1.0, -1.0,  1.0}, uv = { 1, 0 }},  
        { position = { 1.0,  1.0,  1.0}, uv = { 1, 1 }},  
        { position = {-1.0,  1.0,  1.0}, uv = { 0, 1 }},  
        { position = {-1.0, -1.0, -1.0}, uv = { 0, 0 }},  
        { position = {-1.0,  1.0, -1.0}, uv = { 1, 0 }},  
        { position = {-1.0,  1.0,  1.0}, uv = { 1, 1 }},  
        { position = {-1.0, -1.0,  1.0}, uv = { 0, 1 }},  
        { position = { 1.0, -1.0, -1.0}, uv = { 0, 0 }},  
        { position = { 1.0,  1.0, -1.0}, uv = { 1, 0 }},  
        { position = { 1.0,  1.0,  1.0}, uv = { 1, 1 }},  
        { position = { 1.0, -1.0,  1.0}, uv = { 0, 1 }},  
        { position = {-1.0, -1.0, -1.0}, uv = { 0, 0 }},  
        { position = {-1.0, -1.0,  1.0}, uv = { 1, 0 }},  
        { position = { 1.0, -1.0,  1.0}, uv = { 1, 1 }},  
        { position = { 1.0, -1.0, -1.0}, uv = { 0, 1 }},  
        { position = {-1.0,  1.0, -1.0}, uv = { 0, 0 }},  
        { position = {-1.0,  1.0,  1.0}, uv = { 1, 0 }},  
        { position = { 1.0,  1.0,  1.0}, uv = { 1, 1 }},  
        { position = { 1.0,  1.0, -1.0}, uv = { 0, 1 }},  
    }

    // create an index buffer for the cube
    indices := []u16 {
         0,  1,  2,   0,  2,  3,
         6,  5,  4,   7,  6,  4,
         8,  9, 10,   8, 10, 11,
        14, 13, 12,  15, 14, 12,
        16, 17, 18,  16, 18, 19,
        22, 21, 20,  23, 22, 20,
    }

    for &v in vertices {
    	v.color      = color
        v.color.rgb *= v.position.z * .5 + .5
    	v.position   = v.position * half_size + offset
    }

    return mesh_create_from_data({vertices, indices})
}

mesh_create_slope :: proc(
    corner : Slope_Corner,
    size   : [3]f32,
    color  : [4]f32,
) -> Mesh {
    bl :: [2]f32{0, 0}
    br :: [2]f32{1, 0}
    tl :: [2]f32{0, 1}
    tr :: [2]f32{1, 1}

    p0, p1, p2 : [2]f32
    switch corner {
    case .Bottom_Left:
        p0, p1, p2 = bl, br, tl
    case .Bottom_Right:
        p0, p1, p2 = br, tr, bl
    case .Top_Left:
        p0, p1, p2 = tl, bl, tr
    case .Top_Right:
        p0, p1, p2 = tr, tl, br
    }

    vertices := [6]Vertex {
        { position = {p0.x, p0.y, 0}, uv = {0, 0}},
        { position = {p1.x, p1.y, 0}, uv = {1, 0}},
        { position = {p2.x, p2.y, 0}, uv = {0, 1}},
        { position = {p0.x, p0.y, 1}, uv = {0, 0}},
        { position = {p1.x, p1.y, 1}, uv = {1, 0}},
        { position = {p2.x, p2.y, 1}, uv = {0, 1}},
    }

    indices := [24]u16 {
        1, 2, 0,
        5, 4, 3,
        4, 1, 0,  3, 4, 0,
        5, 2, 1,  4, 5, 1,
        3, 0, 2,  5, 3, 2,
    }

    for &v in vertices {
        v.color      = color
        v.color.rgb *= v.position.z
        v.position   = v.position * size
    }

    return mesh_create_from_data({vertices[:], indices[:]})
}


// convert any triangle indices to line indices that can be used for wire drawing
// used dynamic here since it keeps the allocator so we don't need to keep track of it
// also llm wrote this
mesh_create_line_indices :: proc(tri_indices: []u16, allocator := context.allocator) -> [dynamic]u16 {
	tri_count    := len(tri_indices) / 3
	line_indices := make([dynamic]u16, tri_count * 6)

	for i in 0 ..< tri_count {
		i0 := tri_indices[i * 3 + 0]
		i1 := tri_indices[i * 3 + 1]
		i2 := tri_indices[i * 3 + 2]

		line_indices[i * 6 + 0] = i0
		line_indices[i * 6 + 1] = i1
		line_indices[i * 6 + 2] = i1
		line_indices[i * 6 + 3] = i2
		line_indices[i * 6 + 4] = i2
		line_indices[i * 6 + 5] = i0
	}

	return line_indices
}

mesh_destroy :: proc(mesh : ^Mesh) {
    sg.destroy_buffer(mesh.bindings.vertex_buffers[0])
    sg.destroy_buffer(mesh.bindings.index_buffer)
    sg.destroy_view(mesh.bindings.views[0])
}

mesh_triangle_index_buffer_to_line :: proc(index_buffer : []u16, allocator := context.allocator) -> []u16 {
    assert(len(index_buffer) % 3 == 0)
    
    k := 0;
    triangle_count := len(index_buffer) / 3
    line_buffer := make([]u16, len = 6 * triangle_count, allocator = allocator)
    
    for i := 0; i < triangle_count; i += 1 {
        a := index_buffer[3 * i]
        b := index_buffer[3 * i + 1]
        c := index_buffer[3 * i + 2]
        
        line_buffer[k    ] = a
        line_buffer[k + 1] = b;
        line_buffer[k + 2] = b
        line_buffer[k + 3] = c;
        line_buffer[k + 4] = c
        line_buffer[k + 5] = a;
        
        k += 6
    }

    return line_buffer
}
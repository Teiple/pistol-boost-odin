package main

import "core:math/linalg"
import "core:slice"
import "core:fmt"
import "core:math"
import "core:image/png"
import sg "thirdparty/sokol-odin/sokol/gfx"

Debug_Draw_Mode :: enum u8{
    // Must order this way, solid then wire on top
    Triangles,
    Lines,
    Triangles_Overlay,
    Grid_Triangles,
    Lines_Overlay,
}

Debug_Draw_Mode_Resource :: struct {
    pipeline : Pipeline_Type,
    bindings : sg.Bindings,
    
    vbuffer  : sg.Buffer,
    ibuffer  : sg.Buffer,
    vertices : [dynamic]Vertex,
    indices  : [dynamic]u16,

    // Doesn't grow, just for validation, but can be added later
    current_vbuf_cap : uint,
    current_ibuf_cap : uint,
}

Debug_Draw :: struct {
    modes          : [Debug_Draw_Mode]Debug_Draw_Mode_Resource,
    shared_view    : sg.View,
    shared_sampler : sg.Sampler,
    active         : bool,
}

debug_draw_init :: proc(draw : ^Debug_Draw, allocator := context.allocator) {
    draw.shared_view    = sg.make_view({
        texture = { image = sg_placeholder_image }
    })
    draw.shared_sampler = sg.make_sampler({})

    for &mode, mode_id in draw.modes {
        switch mode_id {
            case .Triangles:
                mode.pipeline = .Unlit_Triangles

                mode.current_ibuf_cap = 1024 * 2
                mode.current_vbuf_cap = 1024
                
                mode.vertices  = make([dynamic]Vertex, len = 0, cap = mode.current_vbuf_cap, allocator = allocator)
                mode.indices   = make([dynamic]u16,    len = 0, cap = mode.current_ibuf_cap, allocator = allocator)

                mode.bindings.index_buffer = sg.make_buffer({
                    // write_transient allows us to update the buffer later 
                    usage = { index_buffer = true, write_transient = true },
                    size  =  size_of(u16) * mode.current_ibuf_cap,
                })

                mode.bindings.vertex_buffers[0] = sg.make_buffer({
                    // vertex buffer is the default btw, just to make it clearer
                    usage = { vertex_buffer = true, write_transient = true },
                    size  =  size_of(Vertex) * mode.current_vbuf_cap,
                })
                
                mode.bindings.views[0]    = draw.shared_view
                mode.bindings.samplers[0] = draw.shared_sampler
            case .Lines:
                mode.pipeline = .Unlit_Lines

                mode.current_ibuf_cap = 1024 * 2
                mode.current_vbuf_cap = 1024
                
                mode.vertices  = make([dynamic]Vertex, len = 0, cap = mode.current_vbuf_cap, allocator = allocator)
                mode.indices   = make([dynamic]u16,    len = 0, cap = mode.current_ibuf_cap, allocator = allocator)

                mode.bindings.index_buffer = sg.make_buffer({
                    // write_transient allows us to update the buffer later 
                    usage = { index_buffer = true, write_transient = true },
                    size  =  size_of(u16) * mode.current_ibuf_cap,
                })

                mode.bindings.vertex_buffers[0] = sg.make_buffer({
                    // vertex buffer is the default btw, just to make it clearer
                    usage = { vertex_buffer = true, write_transient = true },
                    size  =  size_of(Vertex) * mode.current_vbuf_cap,
                })

                mode.bindings.views[0]   = draw.shared_view
                mode.bindings.samplers[0] = draw.shared_sampler
            case .Triangles_Overlay:
                mode.pipeline = .Unlit_Triangles_Overlay

                mode.current_ibuf_cap = 1024 * 2
                mode.current_vbuf_cap = 1024
                
                mode.vertices  = make([dynamic]Vertex, len = 0, cap = mode.current_vbuf_cap, allocator = allocator)
                mode.indices   = make([dynamic]u16,    len = 0, cap = mode.current_ibuf_cap, allocator = allocator)

                mode.bindings.index_buffer = sg.make_buffer({
                    // write_transient allows us to update the buffer later 
                    usage = { index_buffer = true, write_transient = true },
                    size  =  size_of(u16) * mode.current_ibuf_cap,
                })

                mode.bindings.vertex_buffers[0] = sg.make_buffer({
                    // vertex buffer is the default btw, just to make it clearer
                    usage = { vertex_buffer = true, write_transient = true },
                    size  =  size_of(Vertex) * mode.current_vbuf_cap,
                })
                
                mode.bindings.views[0]    = draw.shared_view
                mode.bindings.samplers[0] = draw.shared_sampler
            case .Lines_Overlay:      
                mode.pipeline = .Unlit_Lines_Overlay

                mode.current_ibuf_cap = 1024 * 2
                mode.current_vbuf_cap = 1024
                
                mode.vertices  = make([dynamic]Vertex, len = 0, cap = mode.current_vbuf_cap, allocator = allocator)
                mode.indices   = make([dynamic]u16,    len = 0, cap = mode.current_ibuf_cap, allocator = allocator)

                mode.bindings.index_buffer = sg.make_buffer({
                    // write_transient allows us to update the buffer later 
                    usage = { index_buffer = true, write_transient = true },
                    size  =  size_of(u16) * mode.current_ibuf_cap,
                })

                mode.bindings.vertex_buffers[0] = sg.make_buffer({
                    // vertex buffer is the default btw, just to make it clearer
                    usage = { vertex_buffer = true, write_transient = true },
                    size  =  size_of(Vertex) * mode.current_vbuf_cap,
                })

                mode.bindings.views[0]    = draw.shared_view
                mode.bindings.samplers[0] = draw.shared_sampler
            case .Grid_Triangles:
                mode.pipeline = .Unlit_Grid_Triangles

                mode.current_ibuf_cap = 1024 * 2
                mode.current_vbuf_cap = 1024
                
                mode.vertices  = make([dynamic]Vertex, len = 0, cap = mode.current_vbuf_cap, allocator = allocator)
                mode.indices   = make([dynamic]u16,    len = 0, cap = mode.current_ibuf_cap, allocator = allocator)

                mode.bindings.index_buffer = sg.make_buffer({
                    // write_transient allows us to update the buffer later 
                    usage = { index_buffer = true, write_transient = true },
                    size  =  size_of(u16) * mode.current_ibuf_cap,
                })

                mode.bindings.vertex_buffers[0] = sg.make_buffer({
                    // vertex buffer is the default btw, just to make it clearer
                    usage = { vertex_buffer = true, write_transient = true },
                    size  =  size_of(Vertex) * mode.current_vbuf_cap,
                })
                
                mode.bindings.views[0]    = draw.shared_view
                mode.bindings.samplers[0] = draw.shared_sampler
        }
    }
}

debug_draw_destroy :: proc(draw : ^Debug_Draw) {
    for &mode in draw.modes {
        delete(mode.indices)  
        delete(mode.vertices)  
        
        // destroying shared resources multiple time is no-op
        sg.destroy_sampler(mode.bindings.samplers[0])
        sg.destroy_view(mode.bindings.views[0])
        sg.destroy_buffer(mode.bindings.vertex_buffers[0])
        sg.destroy_buffer(mode.bindings.index_buffer)

        // image is place holder hold by the renderer
    }
}

debug_draw_begin :: proc(draw : ^Debug_Draw) {
    draw.active = true
    
    for &mode in draw.modes {
        clear(&mode.indices)
        clear(&mode.vertices)
    }
}

debug_draw_end :: proc(draw : ^Debug_Draw, renderer : ^Renderer, debug_grid_size : f32 = .5) {
    assert(draw.active)
    defer draw.active = false
    
    for &mode, m in draw.modes {
        // Nothing to draw, if draw with zero buffer size sokol will panic (only in debug build)
        if len(mode.indices) == 0 || len(mode.vertices) == 0 {
            continue
        }
 
        if uint(len(mode.indices)) > mode.current_ibuf_cap {
            fmt.eprintfln("Too many indices! %v vs. %v", len(mode.indices), mode.current_ibuf_cap)
            panic("Exceed ibuf cap!")
        }
        if uint(len(mode.vertices)) > mode.current_vbuf_cap {
            fmt.eprintfln("Too many vertices! %v vs. %v", len(mode.vertices), mode.current_vbuf_cap)
            panic("Exceed vbuf cap!")
        }

        sg.write_buffer_transient({
            dst = {
                buffer = mode.bindings.index_buffer, 
            },
            src = {
                data = { ptr = raw_data(mode.indices), size = cast(uint)slice.size(mode.indices[:])}
            }
        })
        sg.write_buffer_transient({
            dst = {
                buffer = mode.bindings.vertex_buffers[0], 
            },
            src = {
                data = { ptr = raw_data(mode.vertices), size = cast(uint)slice.size(mode.vertices[:])}
            }
        })

        renderer_draw_bindings(
            renderer    = renderer,
            bindings    = mode.bindings,
            index_count = len(mode.indices),
            pipeline    = mode.pipeline,
            pip_vars    = {
                grid_size = debug_grid_size
            }
        )
    }
}

debug_draw_push_box :: proc(
    draw      : ^Debug_Draw,
    half_size : [3]f32,
    color     : [4]f32,
    position  : [3]f32 = 0,
    rotation  : quaternion128 = 1,
) {
    assert(draw.active)

    // cube vertex buffer
    vertices := [?]Vertex {
        {{-1.0, -1.0, -1.0}, 1, { 0, 0 }},  
        {{ 1.0, -1.0, -1.0}, 1, { 1, 0 }},  
        {{ 1.0,  1.0, -1.0}, 1, { 1, 1 }},  
        {{-1.0,  1.0, -1.0}, 1, { 0, 1 }},  
        {{-1.0, -1.0,  1.0}, 1, { 0, 0 }},  
        {{ 1.0, -1.0,  1.0}, 1, { 1, 0 }},  
        {{ 1.0,  1.0,  1.0}, 1, { 1, 1 }},  
        {{-1.0,  1.0,  1.0}, 1, { 0, 1 }},  
        {{-1.0, -1.0, -1.0}, 1, { 0, 0 }},  
        {{-1.0,  1.0, -1.0}, 1, { 1, 0 }},  
        {{-1.0,  1.0,  1.0}, 1, { 1, 1 }},  
        {{-1.0, -1.0,  1.0}, 1, { 0, 1 }},  
        {{ 1.0, -1.0, -1.0}, 1, { 0, 0 }},  
        {{ 1.0,  1.0, -1.0}, 1, { 1, 0 }},  
        {{ 1.0,  1.0,  1.0}, 1, { 1, 1 }},  
        {{ 1.0, -1.0,  1.0}, 1, { 0, 1 }},  
        {{-1.0, -1.0, -1.0}, 1, { 0, 0 }},  
        {{-1.0, -1.0,  1.0}, 1, { 1, 0 }},  
        {{ 1.0, -1.0,  1.0}, 1, { 1, 1 }},  
        {{ 1.0, -1.0, -1.0}, 1, { 0, 1 }},  
        {{-1.0,  1.0, -1.0}, 1, { 0, 0 }},  
        {{-1.0,  1.0,  1.0}, 1, { 1, 0 }},  
        {{ 1.0,  1.0,  1.0}, 1, { 1, 1 }},  
        {{ 1.0,  1.0, -1.0}, 1, { 0, 1 }},  
    }
    // 6 faces of the cube, 2 tris each face 
    indices := [?]u16 {
        // back -z, from 0
        0,  1,  2,   0,  2,  3,
        // front +z, from 6
        6,  5,  4,   7,  6,  4,
        // left -x, from 12
        8,  9, 10,   8, 10, 11,
        // right +x, from 18
        14, 13, 12,  15, 14, 12,
        // bottom -y, from 24
        16, 17, 18,  16, 18, 19,
        // top +y, from 30
        22, 21, 20,  23, 22, 20,
    }

    for &v in vertices {
    	v.color    = color
    	v.position = linalg.mul(
            rotation, v.position * half_size
        ) + position
    }

    // TODO: This should be .Triangles, the brush box should use another version of this
    // Or this should have a param the grid option instead
    cur_vbuf_len := len(draw.modes[.Grid_Triangles].vertices)
    vertex_count := len(vertices)

    cur_ibuf_len := len(draw.modes[.Grid_Triangles].indices)
    index_count  := len(indices)

    // offset other vertices that has been added
    indices += u16(cur_vbuf_len)
    
    assert(
        uint(cur_vbuf_len + vertex_count) <= draw.modes[.Grid_Triangles].current_vbuf_cap,
        "Exceed vbuf cap!",
    )

    assert(
        uint(cur_ibuf_len + index_count) <= draw.modes[.Grid_Triangles].current_ibuf_cap,
        "Exceed ibuf cap!",
    )

    append(&draw.modes[.Grid_Triangles].vertices, ..vertices[:])
    append(&draw.modes[.Grid_Triangles].indices,  ..indices[:])
}

debug_draw_push_wire_box :: proc(
    draw      : ^Debug_Draw,
    half_size : [3]f32,
    position  : [3]f32,
    color     : [4]f32,
    rotation  : quaternion128 = 1,
    overlay   : bool = false,
) {
    assert(draw.active)

    mode : Debug_Draw_Mode = overlay ? .Lines_Overlay : .Lines

    vertices := [?]Vertex {
        {{-1.0, -1.0, -1.0}, 1, 0},
        {{ 1.0, -1.0, -1.0}, 1, 0},
        {{ 1.0,  1.0, -1.0}, 1, 0},
        {{-1.0,  1.0, -1.0}, 1, 0},
        {{-1.0, -1.0,  1.0}, 1, 0},
        {{ 1.0, -1.0,  1.0}, 1, 0},
        {{ 1.0,  1.0,  1.0}, 1, 0},
        {{-1.0,  1.0,  1.0}, 1, 0},
    }
    indices := [?]u16 {
        0, 1,  1, 2,  2, 3,  3, 0,
        4, 5,  5, 6,  6, 7,  7, 4,
        0, 4,  1, 5,  2, 6,  3, 7,
    }

    for &v in vertices {
    	v.color    = color
        v.position = linalg.mul(
            rotation, v.position * half_size
        ) + position
    }

    cur_vbuf_len := len(draw.modes[mode].vertices)
    vertex_count := len(vertices)

    cur_ibuf_len := len(draw.modes[mode].indices)
    index_count  := len(indices)

    // offset other vertices that has been added
    indices += u16(cur_vbuf_len)

    assert(
        uint(cur_vbuf_len + vertex_count) <= draw.modes[mode].current_vbuf_cap,
        "Exceed vbuf cap!",
    )

    assert(
        uint(cur_ibuf_len + index_count) <= draw.modes[mode].current_ibuf_cap,
        "Exceed ibuf cap!",
    )

    append(&draw.modes[mode].vertices, ..vertices[:])
    append(&draw.modes[mode].indices,  ..indices[:])
}

debug_draw_push_marker :: proc(
    draw      : ^Debug_Draw,
    position  : [3]f32, 
    color     : [4]f32, 
    half_size : f32  = .25,
    overlay   : bool = false,
) {
    assert(draw.active)

    mode : Debug_Draw_Mode = overlay ? .Lines_Overlay : .Lines

    cur_vbuf_len := len(draw.modes[mode].vertices)
    cur_ibuf_len := len(draw.modes[mode].indices)
    
    vertex_count :: 6
    index_count  :: 6

    vertices : [vertex_count]Vertex = {
        { position = { -1,  0,  0} },
        { position = {  1,  0,  0} },
        { position = {  0, -1,  0} },
        { position = {  0,  1,  0} },
        { position = {  0,  0, -1} },
        { position = {  0,  0,  1} },
    }

    indices : [index_count]u16 = { 0, 1, 2, 3, 4, 5}
    indices += u16(cur_vbuf_len)

    for &v in vertices {
        v.position = v.position * half_size + position
        v.color    = color
    }

    assert(
        uint(cur_vbuf_len + vertex_count) <= draw.modes[mode].current_vbuf_cap,
        "Exceed vbuf cap!",
    )
    assert(
        uint(cur_ibuf_len + index_count) <= draw.modes[mode].current_ibuf_cap,
        "Exceed ibuf cap!",
    )

    append(&draw.modes[mode].vertices, ..vertices[:])
    append(&draw.modes[mode].indices,  ..indices[:])
}

debug_draw_push_sphere :: proc(
    draw     : ^Debug_Draw,
    position : [3]f32,
    radius   : f32,
    color    : [4]f32,
    stacks   : int  = 4,
    sectors  : int  = 8,
    overlay  : bool = false,
) {
    assert(draw.active)

    mode : Debug_Draw_Mode = overlay ? .Triangles_Overlay : .Triangles

    base := u16(len(draw.modes[mode].vertices))

    for i in 0..=stacks {
        phi := math.PI * f32(i) / f32(stacks) - (math.PI * 0.5)
        cos_phi := math.cos(phi)
        sin_phi := math.sin(phi)

        for j in 0..=sectors {
            theta := math.TAU * f32(j) / f32(sectors)
            cos_theta := math.cos(theta)
            sin_theta := math.sin(theta)

            p := [3]f32{
                position.x + radius * cos_phi * cos_theta,
                position.y + radius * sin_phi,
                position.z + radius * cos_phi * sin_theta,
            }


            vertices := [?]Vertex {{position = p, color = color}}

            debug_draw_push_geometry(
                draw     = draw,
                mode     = mode,
                base     = base,
                indices  = {},
                vertices = vertices[:],
            )

        }
    }

    stride := u16(sectors + 1)
    for i in 0..<stacks {
        k1 := u16(i) * stride
        k2 := k1 + stride

        for j in 0..<sectors {
            s := u16(j)
            // TODO: add capacity assertion
            if i != 0 {
                indices := [3]u16 { k1 + s, k1 + s + 1, k2 + s }
                debug_draw_push_geometry(
                    draw     = draw,
                    mode     = mode,
                    base     = base,
                    indices  = indices[:], 
                    vertices = {},
                )
            }
            if i != (stacks - 1) {
                indices := [3]u16 { k1 + s + 1, k2 + s + 1, k2 + s }
                debug_draw_push_geometry(
                    draw     = draw,
                    mode     = mode,
                    base     = base,
                    indices  = indices[:],
                    vertices = {},
                )
            }
        }
    }
}

debug_draw_push_wire_sphere :: proc(
    draw      : ^Debug_Draw,
    radius    : f32,
    position  : [3]f32,
    color     : [4]f32 = {1, 0, 0, 1},
    segments  : int  = 8,
    overlay   : bool = false,
) {
    assert(draw.active)

    mode : Debug_Draw_Mode = overlay ? .Lines_Overlay : .Lines

    base := u16(len(draw.modes[mode].vertices))

    step := math.TAU / f32(segments)

    for i in 0..<segments {
        theta := f32(i) * step
        c := math.cos(theta) * radius
        s := math.sin(theta) * radius
        
        vertices := [3]Vertex {
            {position = {position.x + c, position.y + s, position.z}, color = color},
            {position = {position.x + c, position.y, position.z + s}, color = color},
            {position = {position.x, position.y + c, position.z + s}, color = color},
        }

        next := u16((i + 1) % segments)
        cur  := u16(i)

        indices := [6]u16 {
            cur * 3 + 0, next * 3 + 0,
            cur * 3 + 1, next * 3 + 1,
            cur * 3 + 2, next * 3 + 2,
        }

        debug_draw_push_geometry(
            draw     = draw,
            mode     = mode,
            vertices = vertices[:],
            indices  = indices[:],
            base     = base,
        )
    }
}

debug_draw_push_brush_box :: proc(
    draw         : ^Debug_Draw,
    box          : Brush_Instance(Brush_Box),
    color        : [4]f32,
    wire_color   : [4]f32,
) {
    assert(draw.active)

    debug_draw_push_box(
        draw      = draw,
        half_size = box.size * 0.5,
        color     = color,
        position  = box.origin + box.size * 0.5,
    )

    debug_draw_push_wire_brush_box(
        draw  = draw,
        box   = box,
        color = wire_color,
    )
}

debug_draw_push_brush_slope :: proc(
    draw         : ^Debug_Draw,
    slope        : Brush_Instance(Brush_Slope),
    color        : [4]f32,
    wire_color   : [4]f32,
) {
    assert(draw.active)

    bl := [2]f32{slope.origin.x,                slope.origin.y}
    br := [2]f32{slope.origin.x + slope.size.x, slope.origin.y}
    tl := [2]f32{slope.origin.x,                slope.origin.y + slope.size.y}
    tr := [2]f32{slope.origin.x + slope.size.x, slope.origin.y + slope.size.y}

    p0, p1, p2 : [2]f32
    switch slope.corner {
    case .Bottom_Left:
        p0, p1, p2 = bl, br, tl
    case .Bottom_Right:
        p0, p1, p2 = br, tr, bl
    case .Top_Left:
        p0, p1, p2 = tl, bl, tr
    case .Top_Right:
        p0, p1, p2 = tr, tl, br
    }

    z_min := slope.origin.z
    z_max := slope.origin.z + slope.size.z

    vertices := [6]Vertex {
        {{p0.x, p0.y, z_min}, color, {0, 0}},
        {{p1.x, p1.y, z_min}, color, {1, 0}},
        {{p2.x, p2.y, z_min}, color, {0, 1}},
        {{p0.x, p0.y, z_max}, color, {0, 0}},
        {{p1.x, p1.y, z_max}, color, {1, 0}},
        {{p2.x, p2.y, z_max}, color, {0, 1}},
    }

    indices := [24]u16 {
        1, 2, 0,
        5, 4, 3,
        4, 1, 0,  3, 4, 0,
        5, 2, 1,  4, 5, 1,
        3, 0, 2,  5, 3, 2,
    }

    cur_vbuf_len := len(draw.modes[.Triangles].vertices)
    cur_ibuf_len := len(draw.modes[.Triangles].indices)

    indices += u16(cur_vbuf_len)

    assert(uint(cur_vbuf_len + len(vertices)) <= draw.modes[.Triangles].current_vbuf_cap, "Exceed vbuf cap!")
    assert(uint(cur_ibuf_len + len(indices))  <= draw.modes[.Triangles].current_ibuf_cap, "Exceed ibuf cap!")

    append(&draw.modes[.Triangles].vertices, ..vertices[:])
    append(&draw.modes[.Triangles].indices,  ..indices[:])

    debug_draw_push_wire_brush_slope(
        draw  = draw,
        slope = slope,
        color = wire_color,
    )
}

debug_draw_push_wire_brush_box :: proc(
    draw  : ^Debug_Draw,
    box   : Brush_Instance(Brush_Box),
    color : [4]f32 = {1, 0, 0, 1},
) {
    debug_draw_push_wire_box(
        draw      = draw,
        half_size = box.size * 0.5,
        position  = box.origin + box.size * 0.5,
        color     = color,
    )
}

debug_draw_push_wire_brush_slope :: proc(
    draw  : ^Debug_Draw,
    slope : Brush_Instance(Brush_Slope),
    color : [4]f32 = {1, 0, 0, 1},
) {
    assert(draw.active)

    bl := [2]f32{slope.origin.x,                slope.origin.y}
    br := [2]f32{slope.origin.x + slope.size.x, slope.origin.y}
    tl := [2]f32{slope.origin.x,                slope.origin.y + slope.size.y}
    tr := [2]f32{slope.origin.x + slope.size.x, slope.origin.y + slope.size.y}

    p0, p1, p2 : [2]f32
    switch slope.corner {
    case .Bottom_Left:
        p0, p1, p2 = bl, br, tl
    case .Bottom_Right:
        p0, p1, p2 = br, tr, bl
    case .Top_Left:
        p0, p1, p2 = tl, bl, tr
    case .Top_Right:
        p0, p1, p2 = tr, tl, br
    }

    z_min := slope.origin.z
    z_max := slope.origin.z + slope.size.z

    vertices := [6]Vertex {
        {{p0.x, p0.y, z_min}, color, 0},
        {{p1.x, p1.y, z_min}, color, 0},
        {{p2.x, p2.y, z_min}, color, 0},
        {{p0.x, p0.y, z_max}, color, 0},
        {{p1.x, p1.y, z_max}, color, 0},
        {{p2.x, p2.y, z_max}, color, 0},
    }

    indices := [18]u16 {
        0, 1,  1, 2,  2, 0,
        3, 4,  4, 5,  5, 3,
        0, 3,  1, 4,  2, 5,
    }

    cur_vbuf_len := len(draw.modes[.Lines].vertices)
    cur_ibuf_len := len(draw.modes[.Lines].indices)

    indices += u16(cur_vbuf_len)

    assert(uint(cur_vbuf_len + len(vertices)) <= draw.modes[.Lines].current_vbuf_cap, "Exceed vbuf cap!")
    assert(uint(cur_ibuf_len + len(indices))  <= draw.modes[.Lines].current_ibuf_cap, "Exceed ibuf cap!")

    append(&draw.modes[.Lines].vertices, ..vertices[:])
    append(&draw.modes[.Lines].indices,  ..indices[:])
}

Debug_Grid_Axis :: enum u8 {X, Y, Z}

debug_draw_push_grid :: proc(
    draw       : ^Debug_Draw,
    unit       : f32    = 1,
    size       : f32    = 10,
    axis_color : [4]f32 = {.1, .1, .1 , 1}, // deprecated
    sub_color  : [4]f32 = {.2, .2, .2, 1},
    planes     : bit_set[Debug_Grid_Axis; u8] = {.Y},
) {
    assert(draw.active)

    vertices := &draw.modes[.Lines].vertices
    indices  := &draw.modes[.Lines].indices

    cur_vbuf_len := len(vertices)
    cur_ibuf_len := len(indices)

    vert_index := u16(cur_vbuf_len)
    half_size  := size * .5

    count := int(size / unit)

    vertex_count := 6*3 + 8 * count/2 * card(planes)
    index_count  := 3*2 + 4 * count/2 * card(planes)

    assert(uint(cur_vbuf_len + vertex_count) <= draw.modes[.Lines].current_vbuf_cap, "Exceed vbuf cap!")
    assert(uint(cur_ibuf_len + index_count)  <= draw.modes[.Lines].current_ibuf_cap, "Exceed ibuf cap!")

    append(vertices,
        { position = {         0,          0, -half_size},  color = hsv(200, v = .5)},
        { position = {         0,          0,          0},  color = hsv(200, v = .5)},

        { position = {         0,          0,          0},  color = hsv(200)},
        { position = {         0,          0,  half_size},  color = hsv(200)},
        
        { position = {-half_size,          0,          0},  color = hsv(332, v = .5)},
        { position = {         0,          0,          0},  color = hsv(332, v = .5)},

        { position = {         0,          0,          0},  color = hsv(332)},
        { position = { half_size,          0,          0},  color = hsv(332)},

        { position = {         0, -half_size,          0},  color = hsv(100, v = .5)},
        { position = {         0,          0,          0},  color = hsv(100, v = .5)},

        { position = {         0,          0,          0},  color = hsv(100)},
        { position = {         0,  half_size,          0},  color = hsv(100)},
    )
    append(
        indices,
        vert_index    , vert_index + 1, vert_index + 2, vert_index + 3, vert_index +  4, vert_index +  5,
        vert_index + 6, vert_index + 7, vert_index + 8, vert_index + 9, vert_index + 10, vert_index + 11,
    )
    
    // I think I got why metaprogramming is needed
    if .Y in planes do #unroll for side in ([2]f32{-1, 1}) do for i in 1..=count/2 {
        grid_v := [2]f32{ unit * side * f32(i), half_size}
        append(vertices,
            { position = { grid_v.x, 0, -grid_v.y}, color = sub_color },
            { position = { grid_v.x, 0,  grid_v.y}, color = sub_color },
            { position = {-grid_v.y, 0,  grid_v.x}, color = sub_color },
            { position = { grid_v.y, 0,  grid_v.x}, color = sub_color },
        )
        append(indices, vert_index, vert_index + 1, vert_index + 2, vert_index + 3)
        vert_index += 4
    }
    if .Z in planes do #unroll for side in ([2]f32{-1, 1}) do for i in 1..=count/2 {
        grid_v := [2]f32{ unit * side * f32(i), half_size}
        append(vertices,
            { position = { grid_v.x, -grid_v.y, 0}, color = sub_color },
            { position = { grid_v.x,  grid_v.y, 0}, color = sub_color },
            { position = {-grid_v.y,  grid_v.x, 0}, color = sub_color },
            { position = { grid_v.y,  grid_v.x, 0}, color = sub_color },
        )
        append(indices, vert_index, vert_index + 1, vert_index + 2, vert_index + 3)
        vert_index += 4
    }
    if .X in planes do #unroll for side in ([2]f32{-1, 1}) do for i in 1..=count/2 {
        grid_v := [2]f32{ unit * side * f32(i), half_size}
        append(vertices,
            { position = {0,  grid_v.x, -grid_v.y}, color = sub_color },
            { position = {0,  grid_v.x,  grid_v.y}, color = sub_color },
            { position = {0, -grid_v.y,  grid_v.x}, color = sub_color },
            { position = {0,  grid_v.y,  grid_v.x}, color = sub_color },
        )
        append(indices, vert_index, vert_index + 1, vert_index + 2, vert_index + 3)
        vert_index += 4
    }
}

debug_draw_push_wire_quad :: proc(
    draw    : ^Debug_Draw,
    points  : [4][3]f32,
    color   : [4]f32,
    overlay : bool = false,
) {
    assert(draw.active)

    mode : Debug_Draw_Mode = overlay ? .Lines_Overlay : .Lines

    cur_vbuf_len := len(draw.modes[mode].vertices)
    cur_ibuf_len := len(draw.modes[mode].indices)

    vertex_count :: 4
    index_count  :: 8

    assert(
        uint(cur_vbuf_len + vertex_count) <= draw.modes[mode].current_vbuf_cap,
        "Exceed vbuf cap!",
    )

    assert(
        uint(cur_ibuf_len + index_count) <= draw.modes[mode].current_ibuf_cap,
        "Exceed ibuf cap!",
    )

    append(&draw.modes[mode].vertices,
        { position = points[0], color = color },
        { position = points[1], color = color },
        { position = points[2], color = color },
        { position = points[3], color = color },
    )

    indices : [8]u16 = { 0, 1, 1, 2, 2, 3, 3, 0 }
    indices += u16(cur_vbuf_len)

    append(&draw.modes[mode].indices, ..indices[:])
}


debug_draw_push_quad :: proc(
    draw    : ^Debug_Draw,
    points  : [4][3]f32,
    color   : [4]f32,
) {
    assert(draw.active)

    mode := Debug_Draw_Mode.Triangles

    cur_vbuf_len := len(draw.modes[mode].vertices)
    cur_ibuf_len := len(draw.modes[mode].indices)

    vertex_count :: 4
    index_count  :: 6

    assert(
        uint(cur_vbuf_len + vertex_count) <= draw.modes[mode].current_vbuf_cap,
        "Exceed vbuf cap!",
    )

    assert(
        uint(cur_ibuf_len + index_count) <= draw.modes[mode].current_ibuf_cap,
        "Exceed ibuf cap!",
    )

    append(&draw.modes[mode].vertices,
        { position = points[0], color = color, uv = {0, 0}},
        { position = points[1], color = color, uv = {0, 1}},
        { position = points[2], color = color, uv = {1, 1}},
        { position = points[3], color = color, uv = {1, 0}},
    )

    indices : [6]u16 = { 0, 1, 2, 2, 3, 0 }
    indices += u16(cur_vbuf_len)

    append(&draw.modes[mode].indices, ..indices[:])
}

debug_draw_push_line :: proc(
    draw    : ^Debug_Draw,
    p1      : [3]f32,
    p2      : [3]f32,
    color   : [4]f32,
    overlay : bool = false,
) {
    assert(draw.active)

    mode : Debug_Draw_Mode = overlay ? .Lines_Overlay : .Lines
    
    base := u16(len(draw.modes[mode].vertices))
    
    assert(uint(len(draw.modes[mode].vertices) + 2) <= draw.modes[mode].current_vbuf_cap, "Exceed vbuf cap!")
    assert(uint(len(draw.modes[mode].indices) + 2)  <= draw.modes[mode].current_ibuf_cap, "Exceed ibuf cap!")
    
    append(&draw.modes[mode].vertices, Vertex{position = p1, color = color}, Vertex{position = p2, color = color})
    append(&draw.modes[mode].indices, base, base + 1)
}

@(private = "file")
debug_draw_push_geometry :: proc(
    draw     : ^Debug_Draw,
    mode     : Debug_Draw_Mode,
    vertices : []Vertex,
    indices  : []u16,
    base     : u16,
) {
    assert(draw.active)
    draw_mode := &draw.modes[mode]

    vertex_count := uint(len(draw_mode.vertices) + len(vertices))
    index_count  := uint(len(draw_mode.indices)  + len(indices))

    fmt.assertf(vertex_count <= draw_mode.current_vbuf_cap, "Exceed vbuf cap! %v vs. %v", vertex_count, draw_mode.current_vbuf_cap)
    fmt.assertf(index_count  <= draw_mode.current_ibuf_cap, "Exceed ibuf cap! %v vs. %v", index_count,  draw_mode.current_ibuf_cap)

    append(&draw_mode.vertices, ..vertices)
    for index in indices {
        append(&draw_mode.indices, index + base)
    }
}

debug_draw_current :: proc() -> ^Debug_Draw {
    return game_get_debug_draw()
}
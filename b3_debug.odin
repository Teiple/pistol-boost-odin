package main

import b3 "vendor:box3d"

b3_hex_to_rgba :: proc(color: b3.HexColor) -> [4]f32 {
    c := u32(color)
    return {
        f32((c >> 16) & 0xFF) / 255.0,
        f32((c >> 8) & 0xFF) / 255.0,
        f32(c & 0xFF) / 255.0,
        1.0,
    }
}

b3_create_debug_shape :: proc "c" (debug_shape: ^b3.DebugShape, user_ctx: rawptr) -> rawptr {
    if debug_shape.type == .hullShape {
        return debug_shape.hull
    }
    // TODO: impl other shapes
    return nil
}

b3_draw_shape :: proc "c" (user_shape: rawptr, transform: b3.WorldTransform, color: b3.HexColor, ctx: rawptr) -> bool {
    context = odin_ctx

    draw   := (^Debug_Draw)(ctx)
    hull   := (^b3.HullData)(user_shape)
    points := cast([^][3]f32)b3.GetHullPoints(hull).?
    edges  := cast([^]b3.HullHalfEdge)b3.GetHullEdges(hull).?
    rgba   := b3_hex_to_rgba(color)

    for i in 0 ..< hull.edgeCount {
        e := edges[i]
        if u8(i) < e.twin {
            p1 := b3.TransformWorldPoint(transform, points[e.origin])
            p2 := b3.TransformWorldPoint(transform, points[edges[e.twin].origin])
            debug_draw_push_line(draw, p1, p2, rgba)
        }
    }
    return true
}

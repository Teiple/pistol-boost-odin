package main

import b3 "vendor:box3d"

B3_Debug_Shape :: struct {
    type: b3.ShapeType,
    using _: struct #raw_union {
        hull:    ^b3.HullData,
        sphere:  b3.Sphere,
        capsule: b3.Capsule,
    },
}

b3_create_debug_shape :: proc "c" (debug_shape: ^b3.DebugShape, user_ctx: rawptr) -> rawptr {
    context = odin_ctx
    s := new(B3_Debug_Shape)
    s.type = debug_shape.type
    #partial switch debug_shape.type {
    case .hullShape:
        s.hull = debug_shape.hull
    case .sphereShape:
        s.sphere = debug_shape.sphere^
    case .capsuleShape:
        s.capsule = debug_shape.capsule^
    case:
        free(s)
        return nil
    }
    return s
}

b3_destroy_debug_shape :: proc "c" (user_shape: rawptr, user_ctx: rawptr) {
    context = odin_ctx
    if user_shape != nil {
        free((^B3_Debug_Shape)(user_shape))
    }
}

b3_hex_to_rgba :: proc(color: b3.HexColor) -> [4]f32 {
    c := u32(color)
    return {
        f32((c >> 16) & 0xFF) / 255.0,
        f32((c >> 8) & 0xFF) / 255.0,
        f32(c & 0xFF) / 255.0,
        1.0,
    }
}

b3_draw_shape :: proc "c" (user_shape: rawptr, transform: b3.WorldTransform, color: b3.HexColor, ctx: rawptr) -> bool {
    context = odin_ctx
    
    draw := (^Debug_Draw)(ctx)
    s    := (^B3_Debug_Shape)(user_shape)
    rgba := b3_hex_to_rgba(color)

    #partial switch s.type {
    case .hullShape:
        hull   := s.hull
        points := cast([^][3]f32)b3.GetHullPoints(hull).?
        edges  := cast([^]b3.HullHalfEdge)b3.GetHullEdges(hull).?
        for i in 0 ..< hull.edgeCount {
            e := edges[i]
            if u8(i) < e.twin {
                p1 := b3.TransformWorldPoint(transform, points[e.origin])
                p2 := b3.TransformWorldPoint(transform, points[edges[e.twin].origin])
                debug_draw_push_line(draw, p1, p2, rgba, overlay = true)
            }
        }
    case .sphereShape:
        center := b3.TransformWorldPoint(transform, s.sphere.center)
        debug_draw_push_wire_sphere(draw, s.sphere.radius, center, rgba, overlay = true)
    case .capsuleShape:
        p1 := b3.TransformWorldPoint(transform, s.capsule.center1)
        p2 := b3.TransformWorldPoint(transform, s.capsule.center2)
        // TODO: support debug drawing for capsule when we have times
        debug_draw_push_wire_sphere(draw, s.capsule.radius, p1, rgba, overlay = true)
        debug_draw_push_wire_sphere(draw, s.capsule.radius, p2, rgba, overlay = true)
        debug_draw_push_line(draw, p1, p2, rgba, overlay = true)
    }
    return true
}
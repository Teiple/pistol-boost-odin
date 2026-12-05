package main

import "core:fmt"
import "core:strings"
import "core:io"
import "core:reflect"
import "core:math"
import "core:math/linalg"
import "base:intrinsics"
import "base:runtime"
import "core:encoding/json"

MIN_BRUSH_SIZE :: [3]f32{ .1, .1, .1}
SPAWNER_RADIUS :: f32(0.1)

Brush_Base :: struct {
    origin  : [3]f32,
    size    : [3]f32,
}

Brush :: struct {
    using base : Brush_Base,       
    variant    : Brush_Variant,
}

Brush_Type :: enum u8 {
    Box,
    Slope,
    Spawner,
}

Brush_Variant :: union #no_nil {
    Brush_Box,
    Brush_Slope,
    Brush_Spawner,
}

brush_variant_union_info := reflect.type_info_base(type_info_of(Brush_Variant)).variant.(^runtime.Type_Info_Union)

Brush_Box :: struct {}

Slope_Corner :: enum u8 {
    Bottom_Left,
    Bottom_Right,
    Top_Left,
    Top_Right,
}

Brush_Slope :: struct {
    corner : Slope_Corner,
}

Spawn_Actor :: enum u8 {
    Player
}

Brush_Spawner :: struct {
    actor : Spawn_Actor,
}

Brush_Any :: struct {}

Brush_Instance :: struct($T: typeid)
    where T == Brush_Any || intrinsics.type_is_variant_of(Brush_Variant, T)
{
    using b : ^Brush,
    using v : ^T,
}

Brush_Instance_Any  :: Brush_Instance(Brush_Any)
Brush_Callbacks_Any :: Brush_Callbacks(Brush_Any)

Brush_Callbacks :: struct($T : typeid)
    where T == Brush_Any || intrinsics.type_is_variant_of(Brush_Variant, T)
{
    draw_3d        : proc(brush: Brush_Instance(T), draw: ^Debug_Draw, selected: bool),
    ray_check_hit  : proc(brush: Brush_Instance(T), ray_origin, ray_dir: [3]f32) -> (dist: f32, hit: bool),
    draw_inspector : proc(brush: Brush_Instance(T), scene: ^Scene_Editor, ui: ^Ui, layout: ^Ui_Layout, ctx: Game_Context),
}

// brush_instance :: proc(brush: ^Brush, variant : ^$T) -> Brush_Instance(T) {
//     return { base = brush, var = variant }
// }

brush_get_callbacks :: proc(brush : ^Brush, loc := #caller_location) -> (Brush_Callbacks_Any, Brush_Instance_Any) {
    convert_cbs :: proc(brush : ^Brush, variant : ^$T, cbs : Brush_Callbacks(T)) -> (Brush_Callbacks_Any, Brush_Instance_Any) {
        return transmute(Brush_Callbacks_Any)cbs, { b = brush, v = cast(^Brush_Any)variant }
    }

    switch &v in brush.variant {
    case Brush_Box:
        return convert_cbs(brush, &v, BRUSH_BOX_CALLBACKS)
    case Brush_Slope:
        return convert_cbs(brush, &v, BRUSH_SLOPE_CALLBACKS)
    case Brush_Spawner:
        return convert_cbs(brush, &v, BRUSH_SPAWNER_CALLBACKS)
    }

    panic("Unreachable")
}

@(rodata)
brush_variant_of_types : [Brush_Type]Brush_Variant = {
    .Box     = Brush_Box{},
    .Slope   = Brush_Slope{},
    .Spawner = Brush_Spawner{},
}

brush_create :: proc(type : Brush_Type, origin : [3]f32) -> (brush: Brush) {
    brush.variant = brush_variant_of_types[type]
    brush.origin  = origin
    brush.size    = 1
    return brush
}

brush_can_face_extend :: proc(brush : Brush) -> bool {
    switch _ in brush.variant {
    case Brush_Box, Brush_Slope:
        return true
    case Brush_Spawner:
        return false
    }
    return false
}

// Platform ultility data lookup 
Box_Face :: enum u8 {
    Negative_X,
    Positive_X,
    Negative_Y,
    Positive_Y,
    Negative_Z,
    Positive_Z,
}

get_box_points :: proc(half_size : [3]f32, offset : [3]f32 = 0) -> [8][3]f32 {
    return {
        {-1.0, -1.0, -1.0} * half_size + offset,
        { 1.0, -1.0, -1.0} * half_size + offset,
        { 1.0,  1.0, -1.0} * half_size + offset,
        {-1.0,  1.0, -1.0} * half_size + offset,
        {-1.0, -1.0,  1.0} * half_size + offset,
        { 1.0, -1.0,  1.0} * half_size + offset,
        { 1.0,  1.0,  1.0} * half_size + offset,
        {-1.0,  1.0,  1.0} * half_size + offset,
    }
}

box_unit_face_quads := [Box_Face][4][3]f32 {
    .Negative_X = { {0, 0, 0}, {0, 0, 1}, {0, 1, 1}, {0, 1, 0} },
    .Positive_X = { {1, 0, 0}, {1, 1, 0}, {1, 1, 1}, {1, 0, 1} },
    .Negative_Y = { {0, 0, 0}, {1, 0, 0}, {1, 0, 1}, {0, 0, 1} },
    .Positive_Y = { {0, 1, 0}, {0, 1, 1}, {1, 1, 1}, {1, 1, 0} },
    .Negative_Z = { {0, 0, 0}, {0, 1, 0}, {1, 1, 0}, {1, 0, 0} },
    .Positive_Z = { {0, 0, 1}, {1, 0, 1}, {1, 1, 1}, {0, 1, 1} },
}

box_face_normals := [Box_Face][3]f32 {
    .Negative_X = { -1,  0,  0},
    .Positive_X = {  1,  0,  0},
    .Negative_Y = {  0, -1,  0},
    .Positive_Y = {  0,  1,  0},
    .Negative_Z = {  0,  0, -1},
    .Positive_Z = {  0,  0,  1},
}

box_face_normal_indices := [Box_Face]int {
    .Negative_X = 0,
    .Positive_X = 0,
    .Negative_Y = 1,
    .Positive_Y = 1,
    .Negative_Z = 2,
    .Positive_Z = 2,
}

Box_Unit_Edge :: struct {
    p0 : [3]f32,
    p1 : [3]f32,
    f0 : Box_Face,
    f1 : Box_Face,
}

box_unit_edges := [12]Box_Unit_Edge {
    { {0, 0, 0}, {1, 0, 0}, .Negative_Y, .Negative_Z },
    { {0, 0, 1}, {1, 0, 1}, .Negative_Y, .Positive_Z },
    { {0, 1, 0}, {1, 1, 0}, .Positive_Y, .Negative_Z },
    { {0, 1, 1}, {1, 1, 1}, .Positive_Y, .Positive_Z },

    { {0, 0, 0}, {0, 1, 0}, .Negative_X, .Negative_Z },
    { {0, 0, 1}, {0, 1, 1}, .Negative_X, .Positive_Z },
    { {1, 0, 0}, {1, 1, 0}, .Positive_X, .Negative_Z },
    { {1, 0, 1}, {1, 1, 1}, .Positive_X, .Positive_Z },

    { {0, 0, 0}, {0, 0, 1}, .Negative_X, .Negative_Y },
    { {0, 1, 0}, {0, 1, 1}, .Negative_X, .Positive_Y },
    { {1, 0, 0}, {1, 0, 1}, .Positive_X, .Negative_Y },
    { {1, 1, 0}, {1, 1, 1}, .Positive_X, .Positive_Y },
}

// Platform ultilies

ray_to_line :: proc(
    ray_origin     : [3]f32,
    ray_direction  : [3]f32,
    line_point     : [3]f32,
    line_direction : [3]f32,
) -> (dist_along_line : f32, ok : bool) {
    w0 := ray_origin - line_point
    a  := linalg.dot(ray_direction,  ray_direction)
    b  := linalg.dot(ray_direction,  line_direction)
    c  := linalg.dot(line_direction, line_direction)
    d  := linalg.dot(ray_direction,  w0)
    e  := linalg.dot(line_direction, w0)
    denom := a * c - b * b

    if abs(denom) < 1e-4 do return
    return (a * e - b * d) / denom, true
}

ray_slope_interesect :: proc(
    ray_origin    : [3]f32,
    ray_direction : [3]f32,
    slope_origin  : [3]f32,
    slope_size    : [3]f32,
    slope_corner  : Slope_Corner,
) -> (dist : f32, hit: bool) {
    min_box := slope_origin
    max_box := slope_origin + slope_size

    t_min := (min_box - ray_origin) / ray_direction
    t_max := (max_box - ray_origin) / ray_direction

    t1 := linalg.min(t_min, t_max)
    t2 := linalg.max(t_min, t_max)

    t_near := max(t1.x, t1.y, t1.z)
    t_far  := min(t2.x, t2.y, t2.z)

    if t_far < t_near || t_near < 0 do return 0, false

    // The diagonal plane
    nx, ny, plane_val : f32
    sx := slope_size.x
    sy := slope_size.y
    ox := slope_origin.x
    oy := slope_origin.y

    switch slope_corner {
    case .Bottom_Left:
        nx = sy
        ny = sx
        plane_val = sy * ox + sx * oy + sx * sy
    case .Bottom_Right:
        nx = -sy
        ny = sx
        plane_val = -sy * ox + sx * oy
    case .Top_Left:
        nx = sy
        ny = -sx
        plane_val = sy * ox - sx * oy
    case .Top_Right:
        nx = -sy
        ny = -sx
        plane_val = -sy * ox - sx * oy - sx * sy
    }

    denom := nx * ray_direction.x + ny * ray_direction.y
    numer := plane_val - (nx * ray_origin.x + ny * ray_origin.y)

    if denom < 0 {
        t_near = max(t_near, numer / denom)
    } else if denom > 0 {
        t_far  = min(t_far , numer / denom)
    } else if numer < 0 {
        return 0, false
    }

    return t_near, t_far > t_near && t_near > 0
}

ray_box_intersect :: proc(
    ray_origin    : [3]f32,
    ray_direction : [3]f32,
    box_origin    : [3]f32,
    box_size      : [3]f32,
) -> (dist: f32, face: Box_Face, hit: bool) {
    min_box := box_origin
    max_box := box_origin + box_size

    t_min := (min_box - ray_origin) / ray_direction
    t_max := (max_box - ray_origin) / ray_direction

    t1 := linalg.min(t_min, t_max)
    t2 := linalg.max(t_min, t_max)

    t_near := max(t1.x, t1.y, t1.z)
    t_far  := min(t2.x, t2.y, t2.z)

    if t_far < t_near || t_near < 0 do return

    hit_face: Box_Face
    if t_near == t1.x {
        hit_face = .Negative_X if ray_direction.x > 0 else .Positive_X
    } else if t_near == t1.y {
        hit_face = .Negative_Y if ray_direction.y > 0 else .Positive_Y
    } else {
        hit_face = .Negative_Z if ray_direction.z > 0 else .Positive_Z
    }

    return t_near, hit_face, true
}

ray_sphere_intersect :: proc(
    ray_origin    : [3]f32,
    ray_direction : [3]f32,
    center        : [3]f32,
    radius        : f32,
) -> (dist : f32, hit : bool) {
    oc := ray_origin - center
    a  := linalg.dot(ray_direction, ray_direction)
    b  := linalg.dot(oc, ray_direction)
    c  := linalg.dot(oc, oc) - radius * radius
    discriminant := b * b - a * c
    if discriminant < 0 do return 0, false

    sqrt_d := math.sqrt(discriminant)
    t := (-b - sqrt_d) / a
    if t < 0 {
        t = (-b + sqrt_d) / a
    }
    if t < 0 do return 0, false
    return t, true
}

ray_segment_distance_sqr :: proc(ro, rd, p0, p1: [3]f32) -> f32 {
    u := p1 - p0
    v := rd
    w := p0 - ro

    a := linalg.dot(u, u)
    b := linalg.dot(u, v)
    c := linalg.dot(v, v)
    d := linalg.dot(u, w)
    e := linalg.dot(v, w)

    denom := a * c - b * b
    s: f32 = 0
    t: f32 = 0

    if abs(denom) < 1e-5 {
        s = 0
        t = e / c if c > 1e-5 else 0
    } else {
        s = (b * e - c * d) / denom
        t = (a * e - b * d) / denom
    }

    s = clamp(s, 0, 1)
    t = max(t, 0)

    closest_seg := p0 + s * u
    closest_ray := ro + t * v
    diff := closest_seg - closest_ray
    return linalg.dot(diff, diff)
}

Box_Edge :: struct {
    p0: [3]f32,
    p1: [3]f32,
    f0: Box_Face,
    f1: Box_Face,
}

pick_box_face :: proc(
    ray_origin    : [3]f32,
    ray_direction : [3]f32,
    box_origin    : [3]f32,
    box_size      : [3]f32,
) -> Box_Face {
    if _, face, hit := ray_box_intersect(
        ray_origin    = ray_origin,
        ray_direction = ray_direction,
        box_origin    = box_origin,
        box_size      = box_size,
    ); hit {
        return face
    } 

    edges     := get_box_edges(box_origin, box_size)
    best_dist := max(f32)
    best_face := Box_Face.Negative_X

    for edge in edges {
        n0 := box_face_normals[edge.f0]
        n1 := box_face_normals[edge.f1]

        dot0 := linalg.dot(n0, ray_direction)
        dot1 := linalg.dot(n1, ray_direction)
        // dot < 0 meaning facing towards the ray
        if (dot0 < 0) == (dot1 < 0) do continue

        dist := ray_segment_distance_sqr(ray_origin, ray_direction, edge.p0, edge.p1)
        if dist < best_dist {
            best_dist = dist
            best_face = edge.f0 if dot0 > dot1 else edge.f1
        }
    }

    return best_face
}

pick_box_face_multi :: proc(
    ray_origin    : [3]f32,
    ray_direction : [3]f32,
    brushes       : []Brush,
    indices       : []i32,
) -> (pick_index : i32, pick_face: Box_Face) {
    pick_index = -1

    // Check direct hit first
    best_dist := max(f32)
    for index in indices {
        if !brush_can_face_extend(brushes[index]) do continue

        if dist, face, hit := ray_box_intersect(
            ray_origin    = ray_origin,
            ray_direction = ray_direction,
            box_origin    = brushes[index].origin,
            box_size      = brushes[index].size,
        ); hit && dist < best_dist {
            best_dist  = dist 
            pick_index = index
            pick_face  = face
        }
    }

    if pick_index >= 0 do return

    best_dist = max(f32)
    
    for index in indices {
        if !brush_can_face_extend(brushes[index]) do continue

        edges := get_box_edges(brushes[index].origin, brushes[index].size)
        for edge in edges {
            n0 := box_face_normals[edge.f0]
            n1 := box_face_normals[edge.f1]

            dot0 := linalg.dot(n0, ray_direction)
            dot1 := linalg.dot(n1, ray_direction)
            // dot < 0 meaning facing towards the ray
            if (dot0 < 0) == (dot1 < 0) do continue

            dist := ray_segment_distance_sqr(ray_origin, ray_direction, edge.p0, edge.p1)
            if dist < best_dist {
                best_dist  = dist
                pick_index = index
                pick_face  = edge.f0 if dot0 > dot1 else edge.f1
            }
        }
    }

    return
}

// Find all the coplanar faces
pick_face_extend_targets :: proc(
    lead_index : i32,
    lead_face  : Box_Face,
    brushes    : []Brush,
    indices    : []i32,
    targets    : ^[dynamic]Face_Extend_Target,
) {
    lead_normal       := box_face_normals       [lead_face]
    lead_normal_index := box_face_normal_indices[lead_face]
    lead_center       := brushes[lead_index].origin + brushes[lead_index].size * .5
    lead_face_pos     := lead_center + lead_normal * brushes[lead_index].size * .5

    for index in indices {
        if !brush_can_face_extend(brushes[index]) do continue

        center        := brushes[index].origin + brushes[index].size * .5
        face_position := center + lead_normal * brushes[index].size * .5
        if abs(face_position[lead_normal_index] - lead_face_pos[lead_normal_index]) < 1e-8 {
            append(targets, {
                index          = index,
                initial_origin = brushes[index].origin,
                initial_size   = brushes[index].size,
            })
        }
    }
}

get_box_quad_by_face :: proc(
    box_origin : [3]f32,
    box_size   : [3]f32,
    face       : Box_Face,
    offset     : f32 = 0,
) -> [4][3]f32 {
    unit_quad := box_unit_face_quads[face]
    quad: [4][3]f32
    for i in 0..<4 {
        quad[i] = box_origin + unit_quad[i] * box_size +
            box_face_normals[face] * offset
    }
    return quad
}

get_box_edges :: proc(box_origin, box_size: [3]f32) -> (edges: [12]Box_Edge) {
    for e, i in box_unit_edges {
        edges[i] = {
            p0 = box_origin + e.p0 * box_size,
            p1 = box_origin + e.p1 * box_size,
            f0 = e.f0,
            f1 = e.f1,
        }
    }
    return
}

ray_plane_intersect :: proc(
    ray_origin    : [3]f32,
    ray_direction : [3]f32,
    plane_normal  : [3]f32,
    plane_point   : [3]f32,
) -> (point : [3]f32, hit: bool){
    if abs(linalg.dot(ray_direction, plane_normal)) < 1e-4 {
        return
    }
    t := linalg.dot(plane_point - ray_origin, plane_normal) / linalg.dot(ray_direction, plane_normal)
    if t < 0 do return
    return ray_origin + t * ray_direction, true
}

snap_brush_to_grid :: proc(brush : ^Brush, grid_unit : f32) {
    brush.origin = linalg.round(brush.origin / grid_unit) * grid_unit
    if brush_can_face_extend(brush^) {
        brush.size = linalg.round(brush.size / grid_unit) * grid_unit
        brush.size = linalg.max(brush.size, MIN_BRUSH_SIZE)
    }
}

get_centroid_of_brushes :: proc(brushes : []Brush, indices : []i32) -> (centroid : [3]f32) {
    if len(indices) == 0 do return

    for index in indices {
        brush := brushes[index]
        switch _ in brush.variant {
        case Brush_Box, Brush_Slope:
            centroid += brush.origin + brush.size * .5
        case Brush_Spawner:
            centroid += brush.origin
        }
    }
    centroid /= cast(f32)len(indices) 
    return
}

get_slope_points :: proc(corner : Slope_Corner, size : [3]f32) -> [6][3]f32 {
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

    return {
        {p0.x, p0.y, 0} * size,
        {p1.x, p1.y, 0} * size,
        {p2.x, p2.y, 0} * size,
        {p0.x, p0.y, 1} * size,
        {p1.x, p1.y, 1} * size,
        {p2.x, p2.y, 1} * size,
    }
}


@(private)
_brush_marshalers   : map[typeid]json.User_Marshaler
@(private)
_brush_unmarshalers : map[typeid]json.User_Unmarshaler

// prepare for json serialization
brush_marshalers_init :: proc() {
    _brush_marshalers = make(map[typeid]json.User_Marshaler)
    json.set_user_marshalers(&_brush_marshalers)
    marshal_reg_err := json.register_user_marshaler(typeid_of(Brush_Variant), marshal_brush)
    assert(marshal_reg_err == .None, "Error registering brush marshaler")

    _brush_unmarshalers = make(map[typeid]json.User_Unmarshaler)
    json.set_user_unmarshalers(&_brush_unmarshalers)
    unmarshal_reg_err := json.register_user_unmarshaler(typeid_of(Brush_Variant), unmarshal_brush)
    assert(unmarshal_reg_err == .None, "Error registering brush unmarshaler")
}

brush_marshalers_destroy :: proc() {
    delete(_brush_marshalers)
    delete(_brush_unmarshalers)
}

marshal_brush :: proc(w: io.Writer, v: any, opt: ^json.Marshal_Options) -> (err : json.Marshal_Error) {
    brush := cast(^Brush)v.data
    io.write_string(w, `{"brush_type":`) or_return
    io.write_string(w, `"`) or_return
    reflect.write_type(w, reflect.union_variant_type_info(v)) or_return
    io.write_string(w, `"`) or_return
    io.write_string(w, `,"variant_data":`) or_return
    json.marshal_to_writer(w, any{v.data, reflect.union_variant_typeid(v)}, opt^) or_return
    io.write_string(w, "}") or_return

    return
}

unmarshal_brush :: proc(p: ^json.Parser, v: any) -> json.Unmarshal_Error {
    if p.curr_token.text == "," {
        json.advance_token(p) // skip , if any before it
    }
    json.advance_token(p) // skip {
    json.advance_token(p) // skip "brush_type"
    json.advance_token(p) // skip :
    brush_type := p.curr_token.text // get string, e.g "Brush_Slope"

    variant_id_sb := strings.builder_make(allocator = p.allocator)
    defer strings.builder_destroy(&variant_id_sb)

    variant_id : typeid
    matched    : bool

    for variant in reflect.type_info_base(type_info_of(typeid_of(Brush_Variant))).variant.(^runtime.Type_Info_Union).variants {
        strings.builder_reset(&variant_id_sb)
        reflect.write_type(&variant_id_sb, variant)
        variant_id_name := strings.to_string(variant_id_sb)
        
        if variant_id_name == brush_type[1:len(brush_type)-1] { // Strip two quotes
            variant_id = variant.id
            matched    = true
            break
        }
    }

    if !matched do return {}

    json.advance_token(p) // skip }
    json.advance_token(p) // skip ,
    json.advance_token(p) // skip "variant_data"
    json.advance_token(p) // skip :

    err := json.unmarshal_value(p, any{ v.data, variant_id }, p.flags)
    if err != nil do return err

    reflect.set_union_variant_typeid(v, variant_id)
    json.advance_token(p) // skip }

    return nil
}
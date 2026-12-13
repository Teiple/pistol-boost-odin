package main

import "core:math"
import "base:intrinsics"
import b3 "vendor:box3d"
import "core:fmt"

Bullet :: struct {
    position  : [3]f32,
    direction : [3]f32,
    life_time : f32,
    speed     : f32,
    length    : f32,
    config_id : Bullet_Config_Id,
}

Bullet_Config_Id :: distinct u16

Bullet_Config_Base :: struct {
    damage       : f32,
    max_distance : f32,
    impact_force : f32,
}

Bullet_Config :: struct {
    using base_config : Bullet_Config_Base,
    config_variant    : Bullet_Config_Variant, 
}

Bullet_Config_Instance :: struct($V: typeid)
    where intrinsics.type_is_variant_of(Bullet_Config_Variant, V) {
    using base    : ^Bullet_Config,
    using variant : ^V,
}

Bullet_Config_Variant :: union {
    Projectile_Bullet_Config,
    Hitscan_Bullet_Config,
}

Projectile_Bullet_Config :: struct {
    projectile_speed : f32,
}

Hitscan_Bullet_Config :: struct {

}

bullet_config_instance :: proc(config: ^Bullet_Config, variant : ^$V) -> Bullet_Config_Instance(V) {
    return { base = config, variant = variant}
}

bullet_group_spawn_or_hit :: proc(
    bullets   : ^[dynamic]Bullet,
    position  : [3]f32,
    direction : [3]f32,
    speed     : f32,
    hit_res   : b3.RayResult,
) {
    if hit_res.hit {
        fmt.println("hit")
        return
    }

    append(bullets, {
        life_time = 5,
        length    = .5,
        position  = position,
        direction = direction,
        speed     = speed,
    })
}

bullet_get_hit_query_filter :: proc() -> b3.QueryFilter {
    return physics_query_filter_create(
        collision_layer = {.Bullet},
        collision_mask  = {.Static_World, .Player_Hitbox, .Enemy_Hitbox},
    )
}

bullet_group_update_3d :: proc(bullets : ^[dynamic]Bullet, physics : ^Physics, dt : f32) {
    query_filter := bullet_get_hit_query_filter()

    #reverse for &bullet, i in bullets  {
        prev_position    := bullet.position
        bullet.position  += bullet.speed * bullet.direction * dt 
        bullet.life_time -= dt

        if bullet.life_time < 0 {
            unordered_remove(bullets, i)
        }

        if res := b3.World_CastRayClosest(
            worldId     = physics.world,
            origin      = prev_position,
            translation = (bullet.position + bullet.direction * bullet.length) - prev_position,
            filter      = query_filter,
        ); res.hit {
            unordered_remove(bullets, i)
        }
    }
}

bullet_group_draw_3d :: proc(bullets : []Bullet) {
    quad_points : [4][3]f32 : {
        {-.5, -.5, 0}, {-.5, .5, 0}, {.5, .5, 0}, {.5, -.5, 0}
    }

    for &bullet in bullets {
        angle := math.atan2(bullet.direction.y, bullet.direction.x)

        points := quad_points
        for &p in points {
            p    += { .5, 0, 0 }
            p    *= { bullet.length, .2, .1 }
            p.xy  = rotate_vector_2d(p.xy, angle)
            p    += bullet.position
        }

        debug_draw_push_marker(
            draw     = debug_draw_current(),
            position = bullet.position,
            color    = hsv(120),
        )

        debug_draw_push_quad(
            draw    = debug_draw_current(),
            points  = points,
            color   = hsv(300),
        )
    }
}
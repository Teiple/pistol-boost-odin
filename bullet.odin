package main

import "core:math"
import "base:intrinsics"

Bullet :: struct {
    position  : [3]f32,
    direction : [3]f32,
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

bullet_group_update_3d :: proc(bullets : []Bullet, dt : f32) {
    for &bullet in bullets {
        bullet.position += bullet.direction * dt 
    }
}

bullet_group_draw_3d :: proc(draw : ^Debug_Draw, bullets : []Bullet) {
    quad_points : [4][3]f32 : {
        {-1, -1, 0}, {-1, 1, 0}, {1, 1, 0}, {1, -1, 0}
    }

    for &bullet in bullets {
        angle := math.atan2(bullet.direction.y, bullet.direction.x)

        points := quad_points
        for &p in points {
            p   *= {.1, .05, .1}
            p.xy = matrix[2, 2]f32 {
                    math.cos(angle), -math.sin(angle), 
                    math.sin(angle),  math.cos(angle), 
                } * p.xy
            p   += bullet.position
        }
        
        debug_draw_push_quad(
            draw   = draw,
            points = points,
            color  = hsv(300)
        )
    }
}
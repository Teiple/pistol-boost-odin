package main

import "core:math"
import "base:intrinsics"
import b3 "vendor:box3d"
import "core:fmt"

Bullet :: struct {
    position  : [3]f32,
    direction : [3]f32,
    life_time : f32,
    config_id : Bullet_Config_Id,
    speed     : f32,    
    traveled_distance : f32,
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

bullet_group_update_3d :: proc(
    bullets                    : ^[dynamic]Bullet,
    physics                    : ^Physics,

    effects : struct {
        particle_system : ^Particle_System,
        fade_effect : struct {
            effect_index  : int,
            emitter_index : int,
        },
        hit_effect_index : int,
    },

    dt : f32,
) {
    query_filter := bullet_get_hit_query_filter()

    #reverse for &bullet, i in bullets  {
        prev_position             := bullet.position
        bullet.position           += bullet.speed * bullet.direction * dt 
        bullet.traveled_distance  += bullet.speed * dt 
        bullet.life_time -= dt

        if bullet.life_time < 0 {
            unordered_remove(bullets, i)
            continue
        }

        bullet_width      :: .08
        bullet_color_hue  :: 54
        max_bullet_length :: 2 
        @(static, rodata)
        inversed_bullet_width : f32 = 1 / bullet_width

        if res : b3.RayResult = b3.World_CastRayClosest(
            worldId     = physics.world,
            origin      = prev_position,
            translation = bullet.position - prev_position,
            filter      = query_filter,
        ); res.hit {
            bullet.traveled_distance -= (1 - res.fraction) * bullet.speed * dt

            particle_system_effect_emit_particle(
                ps            = effects.particle_system,
                effect_index  = effects.fade_effect.effect_index, 
                emitter_index = effects.fade_effect.emitter_index, 
                particle      = Particle {
                    color_initial = hsv(bullet_color_hue),
                    stretch_size  = min(bullet.traveled_distance, max_bullet_length) * inversed_bullet_width,
                    pivot_offset  = {0, -.5},
                    position      = res.point,
                    size_initial  = bullet_width,
                    texture       = .Bullet,
                    velocity      = bullet.direction * 0.001, // required for stretched billboard to work. why do I re-do Unity querk here?
                },
                opts = {
                    recalculate_life_time = true,
                },
            )

            particle_system_effect_play(effects.particle_system, effects.hit_effect_index, position = res.point, direction = res.normal)

            unordered_remove(bullets, i)
            continue
        }

        particle_system_push_immediate_particle(effects.particle_system, Particle {
            color         = hsv(bullet_color_hue),
            velocity      = bullet.direction * bullet.speed,
            stretch_size  = min(bullet.traveled_distance, max_bullet_length) * inversed_bullet_width,
            pivot_offset  = {0, -.5},
            position      = bullet.position,
            size          = bullet_width,
            texture       = .Bullet,
        })
    }
}

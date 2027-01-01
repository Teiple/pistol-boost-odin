package main

import "core:math"
import "base:intrinsics"
import b3 "vendor:box3d"
import "core:fmt"

Bullets :: distinct [dynamic]Bullet

Bullet :: struct {
    position          : [3]f32,
    direction         : [3]f32,
    life_time         : f32,
    traveled_distance : f32,
    config            : Bullet_Config
}

Bullet_Config :: struct {
    speed        : f32,
    damage       : f32,
    max_distance : f32,
    life_time    : f32,
    visual : struct {
        width      : f32,
        length     : f32,
        texture    : Particle_Texture_Id,
        hit_effect : Effect_Id, 
    }
}

bullets_spawn_or_hit :: proc(
    bullets   : ^Bullets,
    position  : [3]f32,
    direction : [3]f32,
    config    : Bullet_Config,
    hit       : b3.RayResult = {},
) {
    if hit.hit {
        return
    }

    append(bullets, {
        position  = position,
        direction = direction,
        life_time = config.life_time,
        config    = config,
    })
}

bullet_get_hit_query_filter :: proc() -> b3.QueryFilter {
    return physics_query_filter_create(
        collision_layer = { .Bullet },
        collision_mask  = { .Static_World, .Player_Hitbox, .Enemy_Hitbox},
    )
}

bullets_physics_update :: proc(
    bullets : ^Bullets,
    ctx     : Game_Context,
    dt      : f32,
) {
    query_filter := bullet_get_hit_query_filter()

    #reverse for &bullet, i in bullets  {
        prev_position             := bullet.position
        bullet.position           += bullet.config.speed * bullet.direction * dt 
        bullet.traveled_distance  += bullet.config.speed * dt 
        bullet.life_time -= dt

        if bullet.life_time < 0 {
            unordered_remove(bullets, i)
            continue
        }

        if res : b3.RayResult = b3.World_CastRayClosest(
            worldId     = ctx.scene_vars.physics.world,
            origin      = prev_position,
            translation = bullet.position - prev_position,
            filter      = query_filter,
        ); res.hit {
            bullet.traveled_distance -= (1 - res.fraction) * bullet.config.speed * dt

            // it's safe to put visual command here, since it will be execute on whatever frame it happens

            particle_system_effect_emit_particle(
                ps            = ctx.scene_vars.particle_system,
                effect        = .Bullet_Trail_Fade, 
                emitter_index = 0, 
                particle      = Particle {
                    color_initial = WHITE,
                    stretch_size  = min(bullet.traveled_distance, bullet.config.visual.length) / bullet.config.visual.width,
                    pivot_offset  = {0, -.5},
                    position      = res.point,
                    size_initial  = bullet.config.visual.width,
                    texture       = bullet.config.visual.texture,
                    velocity      = bullet.direction * 0.001, // required for stretched billboard to work. why do I re-do Unity querk here?
                },
                opts = {
                    recalculate_life_time = true,
                },
            )

            particle_system_effect_play(ctx.scene_vars.particle_system, bullet.config.visual.hit_effect, position = res.point, direction = res.normal)

            unordered_remove(bullets, i)
            continue
        }        
    }
}

// This can be put directly into physics_update since physics can have no ticks at some frames
bullets_update :: proc(bullets : ^Bullets, ctx : Game_Context, dt : f32) {
    for &bullet in bullets  {
        particle_system_push_immediate_particle(ctx.scene_vars.particle_system, Particle {
            color         = WHITE,
            velocity      = bullet.direction * bullet.config.speed,
            stretch_size  = min(bullet.traveled_distance, bullet.config.visual.length) / bullet.config.visual.width,
            pivot_offset  = {0, -.5},
            position      = bullet.position,
            size          = bullet.config.visual.width,
            texture       = bullet.config.visual.texture,
        })
    }
}
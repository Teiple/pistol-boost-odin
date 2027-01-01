package main

import "core:math"
import "core:math/linalg"
import "base:intrinsics"
import b3 "vendor:box3d"
import "core:fmt"

Bullets :: distinct [dynamic]Bullet

Bullet :: struct {
    prev_position     : [3]f32,
    position          : [3]f32,
    direction         : [3]f32,
    life_time         : f32,

    traveled_distance      : f32,
    prev_traveled_distance : f32,
    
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
        position      = position,
        // Prev position always set through bullets_physics_update, but that doesn't guarantee to run every frame  
        prev_position = position,
        direction     = direction,
        life_time     = config.life_time,
        config        = config,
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
        bullet.prev_position       = bullet.position
        bullet.position           += bullet.config.speed * bullet.direction * dt 
        
        bullet.prev_traveled_distance  = bullet.traveled_distance 
        bullet.traveled_distance      += bullet.config.speed * dt 
        
        bullet.life_time -= dt

        if bullet.life_time < 0 {
            unordered_remove(bullets, i)
            continue
        }

        if res : b3.RayResult = b3.World_CastRayClosest(
            worldId     = ctx.scene_vars.physics.world,
            origin      = bullet.prev_position,
            translation = bullet.position - bullet.prev_position,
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
// We also some interpolation since the movement was update on physics_update
bullets_update :: proc(bullets : ^Bullets, ctx : Game_Context, dt : f32) {
    physics_alpha := physics_get_alpha(ctx.scene_vars.physics)
    for &bullet in bullets  {
        // NOTE: incase with bullets appeneded late (after physics_update), that frame the bullets won't have any motion
        // Because it missed physics_update, that case if we were to drawn with a 0 traveled_distance, stretch_size
        // got turned off by the shader and we got a normal billboard with bullet.config.visual.width 
        if bullet.traveled_distance == 0 do continue
        particle_system_push_immediate_particle(ctx.scene_vars.particle_system, Particle {
            color         = WHITE,
            velocity      = bullet.direction * bullet.config.speed,
            stretch_size  = min(linalg.lerp(bullet.prev_traveled_distance, bullet.traveled_distance, physics_alpha), bullet.config.visual.length) / bullet.config.visual.width,
            pivot_offset  = {0, -.5},
            position      = linalg.lerp(bullet.prev_position, bullet.position, physics_alpha),
            size          = bullet.config.visual.width,
            texture       = bullet.config.visual.texture,
        })
    }
}

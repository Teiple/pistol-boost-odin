package main

import "core:math"

Bullet :: struct {
    position  : [3]f32,
    direction : [3]f32, 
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
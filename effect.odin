package main

Effect_Id :: enum {
    Muzzle,
    Bullet_Trail_Fade,
    Hit_Dust,
    Hit_Energy,
}

@(rodata)
effect_intializers : [Effect_Id](proc(ps : ^Particle_System) -> Particle_Effect) = {
    .Muzzle            = effect_muzzle,
    .Bullet_Trail_Fade = effect_bullet_trail_fade,
    .Hit_Dust          = effect_hit_dust,
    .Hit_Energy        = effect_hit_energy,
}

effect_muzzle :: proc(ps : ^Particle_System) -> Particle_Effect {
    return {
        emitters = particle_system_push_emitters(ps, {
            config = {
                direction     = { 1, 0, 0 },
                color_initial = particle_system_push_gradient(ps,
                    { 0,   hsv(50, a = .5) },
                    { 1.0, hsv(60, a = .8) }
                ),
                burst_rate   = 2,
                size_initial = {.1, .15},
                size_ramp    = .Out_Sine,
                life_time    = {.1, .15},
                speed        = 0.001,
                spread_angle = { 0, 10},
                pivot_offset = { 0, .5 },
                stretch_size = 4,
                texture      = .Spike,
            }}, {
            config = {
                direction     = { 1, 0, 0 },
                color_initial = particle_system_push_gradient(ps,
                    { 0,   hsv(45, a = .5) },
                    { 1.0, hsv(55, a = .8) }
                ),
                burst_rate   = 10,
                size_initial = {.1, .15},
                size_ramp    = .Out_Sine,
                life_time    = {.1, .15},
                speed        = 0.001,
                spread_angle = { 60, 80 }, 
                pivot_offset = { 0, .5 },
                stretch_size = 2,
                texture      = .Spike,
            }}, {
            config = {
                color_initial = particle_system_push_gradient(ps,
                    { 0,   hsv(45, s = .5, a = .5) },
                    { 1.0, hsv(55, s = .5, a = .5) }
                ),
                burst_rate   = 1,
                size_initial = {.2, .3},
                life_time    = {.05, .1},
                texture      = .Glow,
            }},
        )
    }
}

effect_bullet_trail_fade :: proc(ps : ^Particle_System) -> Particle_Effect {
    return {
        emitters = particle_system_push_emitters(ps, {
            config = {
                size_ramp = .Reversed_Out_Cubic,
                life_time = {.05, .1},
            }}
        )
    }
}

effect_hit_dust :: proc(ps : ^Particle_System) -> Particle_Effect {
    return {
        emitters = particle_system_push_emitters(ps, {
            config = {
                direction     = { 0, 1, 0 },
                color_initial = particle_system_push_gradient(ps,
                    { 0,   hsv(0, s = 0, v = 0.5, a = .5) },
                    { 1.0, hsv(0, s = 0, v = 0.8, a = .8) }
                ),
                burst_rate   = 10,
                size_initial = {.1, .15},
                size_ramp    = .Out_Sine,
                life_time    = {.1, .15},
                speed        = 0.001,
                spread_angle = { 60, 80 }, 
                pivot_offset = { 0, .5 },
                stretch_size = 2,
                texture      = .Spike,
            }}, {
            config = {
                color_initial = particle_system_push_gradient(ps,
                    { 0,   hsv(0, s = 0, v = 0.5, a = .5) },
                    { 1.0, hsv(0, s = 0, v = 0.8, a = .5) }
                ),
                burst_rate   = 1,
                size_initial = {.2, .3},
                life_time    = {.05, .1},
                texture      = .Glow,
            }},
        )
    }
}

effect_hit_energy :: proc(ps : ^Particle_System) -> Particle_Effect {
    return {
        emitters = particle_system_push_emitters(ps, {
            config = {
                direction     = { 0, 1, 0 },
                color_initial = particle_system_push_gradient(ps,
                    { 0,   hsv(156, s = .5, v = 0.5, a = .5) },
                    { 1.0, hsv(156, s =  1, v = 0.8, a = .8) }
                ),
                burst_rate   = 4,
                size_initial = {.1, .3},
                size_ramp    = .Out_Sine,
                life_time    = {.1, .15},
                speed        = 0.001,
                spread_angle = { 0, 50 }, 
                pivot_offset = { 0, .5 },
                stretch_size = { 3, 6},
                texture      = .Spike,
            }}, {
            config = {
                direction     = { 0, 1, 0 },
                color_initial = particle_system_push_gradient(ps,
                    { 0,   hsv(156, s = .7, v = 0.5, a = .5) },
                    { 1.0, hsv(156, s = .6, v = 0.8, a = .5) }
                ),
                burst_rate   = 1,
                speed        = 2,
                size_initial = {.35, .5},
                life_time    = {.1, .15},
                texture      = .Glow,
            }}, {
            config = {
                direction     = { 0, 1, 0 },
                spread_angle  = { 0, 30 },
                speed         = { 1, 5 },
                gravity       = 6,
                color_initial = particle_system_push_gradient(ps,
                    { 0,   hsv(156, s = .7, v = 0.5) },
                    { 1.0, hsv(156, s = .5, v = 0.8) }
                ),
                burst_rate   = 4,
                size_initial = {.05, .1},
                life_time    = {.3,  .5},
                texture      = .Circle_01,
            }},
        )
    }
}
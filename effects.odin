package main

effects_muzzle :: proc(ps : ^Particle_System) -> int {
	return particle_system_push_effect(ps, {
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
                    { 0,   hsv(30, a = .5) },
                    { 1.0, hsv(40, a = .8) }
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
                    { 0,   hsv(30, s = .5, a = .5) },
                    { 1.0, hsv(40, s = .5, a = .5) }
                ),
                burst_rate   = 1,
                size_initial = {.2, .3},
                life_time    = {.05, .1},
                texture      = .Glow,
            }},
        )
    })
}

effects_bullet_trail_fade :: proc(ps : ^Particle_System) -> int {
    return particle_system_push_effect(ps, {
        emitters = particle_system_push_emitters(ps, {
            config = {
                size_ramp = .Reversed_Out_Cubic,
                life_time = {.05, .1},
            }}
        )
    })
}

effects_hit_dust :: proc(ps : ^Particle_System) -> int {
    return particle_system_push_effect(ps, {
        emitters = particle_system_push_emitters(ps, {
            // config = {
            //     direction     = { 0, 1, 0 },
            //     color_initial = particle_system_push_gradient(ps,
            //         { 0,   hsv(50, a = .5) },
            //         { 1.0, hsv(60, a = .8) }
            //     ),
            //     burst_rate   = 2,
            //     size_initial = {.1, .15},
            //     size_ramp    = .Out_Sine,
            //     life_time    = {.1, .15},
            //     speed        = 0.001,
            //     spread_angle = { 0, 10},
            //     pivot_offset = { 0, .5 },
            //     stretch_size = 4,
            //     texture      = .Spike,
            // }}, {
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
                    { 0,   hsv(30, s = .5, a = .5) },
                    { 1.0, hsv(40, s = .5, a = .5) }
                ),
                burst_rate   = 1,
                size_initial = {.2, .3},
                life_time    = {.05, .1},
                texture      = .Glow,
            }},
        )
    })
}
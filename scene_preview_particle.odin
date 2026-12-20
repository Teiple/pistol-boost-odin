package main

import sapp "thirdparty/sokol-odin/sokol/app"
import "core:fmt"

Scene_Preview_Particle :: struct {
    free_cam        : Free_Camera,
    particle_system : Particle_System,
    particle_effect : int,
}

SCENE_PREVIEW_PARTICLE_CALLBACKS : Scene_Callbacks(^Scene_Preview_Particle) : {
    init = proc(scene : ^Scene_Preview_Particle, ctx : Game_Context) {
        free_camera_init_default(&scene.free_cam, ctx.viewport)
        particle_system_init(&scene.particle_system)

        scene.particle_effect = particle_system_push_effect(&scene.particle_system, {
            emitters = particle_system_push_emitters(&scene.particle_system, {
                config = {
                    direction    = { 0, 1, 0 },
                    color        = particle_system_push_gradient(&scene.particle_system,
                        { 0,   hsv(200) },
                        { 1.0, hsv(300) }
                    ),
                    burst_rate   = 10,
                    size_initial = {.1, .3},
                    size_ramp    = .Reversed_Out_Cubic,
                    gravity      = 10,
                    life_time    = {1, 2},
                    speed        = { 5, 10},
                    spread_angle = 45, 
                    // stretch_size = 2,
                    pivot_offset = {0, .5},
                }
            })
        })
    },
    destroy = proc(scene : ^Scene_Preview_Particle, ctx : Game_Context) {
        particle_system_destroy(&scene.particle_system)
    },
    update_ui = proc(scene : ^Scene_Preview_Particle, ctx : Game_Context) {
        ui_push_text(
            ui     = ctx.ui,
            text   = fmt.tprintf("FPS: % 4.f", ctx.frame_time.average_fps),
            anchor = {
                element = { 0, 0},
                parent  = { 0, 0},
                offset =  {16, 0}
            }
        )
    },
    update_3d = proc(scene : ^Scene_Preview_Particle, ctx : Game_Context, dt : f32) {
        debug_draw_push_grid(
            draw       = debug_draw_current(),
            unit       = 1,
            size       = 10,
            axis_color = hsv(145, .8, .5), 
            sub_color  = hsv(0, 0, .2), 
            planes     = {.Y},
        )
        free_camera_update(&scene.free_cam, ctx, dt)
        if ctx.mouse.state[.Left] == .Pressed {
            particle_system_effect_play(&scene.particle_system, scene.particle_effect, {0, 0, 0})
        }
        particle_system_update(&scene.particle_system, dt)
    },
    input_ui  = proc(scene : ^Scene_Preview_Particle, ctx : Game_Context, ev : sapp.Event) {
        if ev.type == .KEY_DOWN && ev.key_code == .ESCAPE {
            game_request_switch_scene(Scene_Main_Menu{})
        }
    },
    input_3d  = proc(scene : ^Scene_Preview_Particle, ctx : Game_Context, ev : sapp.Event) {
        free_camera_input(&scene.free_cam, ev)
    },
    draw_3d  = proc(scene: ^Scene_Preview_Particle, ctx : Game_Context, renderer: ^Renderer) {
        particle_system_draw(&scene.particle_system, renderer)
    },
}
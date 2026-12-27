package main

import sapp "thirdparty/sokol-odin/sokol/app"
import "core:fmt"
import "core:math"

Scene_Preview_Enemy :: struct {
    free_cam     : Free_Camera,
    turret       : Turret,
    
    turret_hulls         : []Collider_Hull_Def,
    turret_hit_box_hulls : []Collider_Hull_Def,
    
    turret_hulls_watch         : Json_Watch([]Collider_Hull_Def),
    turret_hit_box_hulls_watch : Json_Watch([]Collider_Hull_Def),
}

SCENE_PREVIEW_ENEMY_CALLBACKS : Scene_Callbacks(^Scene_Preview_Enemy) : {
    init = proc(scene : ^Scene_Preview_Enemy, ctx : Game_Context) {
        free_camera_init_default(&scene.free_cam, ctx.viewport, {.05, .5, 2})
        scene.free_cam.mode_orthogonal.size = 1
        scene.free_cam.mode_orthogonal.allow_shortcuts = true

        turret_init(&scene.turret, nil, initial_position = {0,0,0}, preview = true)

        scene.turret_hulls_watch.path         = "./turret_collider_defs"
        scene.turret_hit_box_hulls_watch.path = "./turret_hit_box_defs"

        for &bone in scene.turret.model.bones {
            fmt.println(bone.name)
        }
    },
    destroy = proc(scene : ^Scene_Preview_Enemy, ctx : Game_Context) {
        turret_destroy(&scene.turret)
        delete(scene.turret_hulls)
        delete(scene.turret_hit_box_hulls)
    },
    update_ui = proc(scene : ^Scene_Preview_Enemy, ctx : Game_Context) {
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
    update_3d = proc(scene : ^Scene_Preview_Enemy, ctx : Game_Context, dt : f32) {
        if new_value, changed := json_watch_poll(&scene.turret_hulls_watch, dt, allocator = context.allocator); changed {
            delete(scene.turret_hulls, allocator = context.allocator)
            scene.turret_hulls = new_value
        }

        collider_push_debug_definitions(scene.turret_hulls, color = hsv(200, v = .3), overlay = true)

        if new_value, changed := json_watch_poll(&scene.turret_hit_box_hulls_watch, dt, allocator = context.allocator); changed {
            delete(scene.turret_hit_box_hulls, allocator = context.allocator)
            scene.turret_hit_box_hulls = new_value
        }

        collider_push_debug_definitions(scene.turret_hit_box_hulls, color = hsv(54), overlay = true)

        debug_draw_push_grid(
            draw       = debug_draw_current(),
            unit       = 1,
            size       = 10,
            axis_color = hsv(145, .8, .5), 
            sub_color  = hsv(0, 0, .2), 
            planes     = {.Y},
        )
        free_camera_update(&scene.free_cam, ctx, dt)
        turret_update(&scene.turret, ctx, dt)
    },
    input_ui  = proc(scene : ^Scene_Preview_Enemy, ctx : Game_Context, ev : sapp.Event) {
        if ev.type == .KEY_DOWN && ev.key_code == .ESCAPE {
            game_request_switch_scene(Scene_Main_Menu{})
        }
    },
    input_3d  = proc(scene : ^Scene_Preview_Enemy, ctx : Game_Context, ev : sapp.Event) {
        free_camera_input(&scene.free_cam, ev)
    },
    draw_3d  = proc(scene: ^Scene_Preview_Enemy, ctx : Game_Context, renderer: ^Renderer) {
        turret_draw(&scene.turret, renderer)
    },
}
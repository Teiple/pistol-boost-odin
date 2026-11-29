package main

import sapp "sokol-odin/sokol/app"

Scene_Init :: struct {
    selected_level : int,
}

Scene_Gameplay :: struct {
    meshes        : [dynamic]Mesh,
    physics       : Physics,
    follow_camera : Follow_Camera,
    init          : Scene_Init,
    menu_stack    : Menu_Stack,
    player        : Player,
    arena         : Arena,
    debug_draw    : Debug_Draw,
    platforms     : [dynamic]Platform
}

SCENE_GAMEPLAY_CALLBACKS : Scene_Callbacks(^Scene_Gameplay) : {
	init = proc(scene : ^Scene_Gameplay, ctx : Game_Context) {
        scene.meshes = make([dynamic]Mesh)
        
        menu_stack_init(&scene.menu_stack)
        
        physics_init(&scene.physics)

        player_spawn_position : [3]f32 = {0, 2, 0}

        player_init(&scene.player, &scene.physics, player_spawn_position)
        follow_camera_init(&scene.follow_camera)

        viewport_set_clear_color(ctx.viewport, hsv(140, 0.4, 0.2))

        debug_draw_init(&scene.debug_draw)

        map_save, loaded := editor_load_map_save()
        if !loaded do panic("Cannot load map!")
        defer editor_unload_map_save(&map_save)

        scene.platforms = make([dynamic]Platform, len = 0, cap = 20)
        append(&scene.platforms, ..map_save.platforms)

        arena_init(&scene.arena, &scene.physics, scene.platforms[:])

        camera_init_default(ctx.camera)
    },
    destroy = proc(scene : ^Scene_Gameplay, ctx : Game_Context) {
        debug_draw_destroy(&scene.debug_draw)
        arena_destroy(&scene.arena)
        
        player_destroy(&scene.player)
        physics_destroy(&scene.physics)

        menu_stack_destroy(&scene.menu_stack)
        
        for &m in scene.meshes {
            mesh_destroy(&m)
        }
        delete(scene.meshes)

        delete(scene.platforms)
    },
    update_ui = proc(scene : ^Scene_Gameplay, ctx : Game_Context) {
        if menu_stack_active(&scene.menu_stack) do ui_capture_input(ctx.ui)
        menu_stack_update_ui(&scene.menu_stack, ctx)
    },
    update_3d = proc(scene : ^Scene_Gameplay, ctx : Game_Context, dt : f32) {        
        debug_draw_begin(&scene.debug_draw)
        physics_update_3d(&scene.physics, dt)
        player_update_3d(
            &scene.player,
            ctx = {
                camera   = ctx.camera,
                viewport = ctx.viewport,
                audio    = ctx.audio,
                mouse    = !ui_input_captured(ctx.ui) ? {
                    position  = ctx.mouse.position,
                    primary   = ctx.mouse.state[.Left],
                    secondary = ctx.mouse.state[.Right],
                } : {},
            },
            dt  = dt,
        )
        follow_camera_update_3d(
            follow_cam    = &scene.follow_camera,
            camera        = ctx.camera,
            target_pos    = player_get_interpolated_position(
                &scene.player,
                &scene.physics,
            ),
            dt = dt,
        )
    },
    draw_3d = proc(scene : ^Scene_Gameplay, ctx : Game_Context, renderer : ^Renderer) {
        arena_draw_3d(&scene.arena, renderer)
        player_draw_3d(&scene.player, &scene.physics, renderer)
        debug_draw_3d(&scene.debug_draw, renderer)
    },
    input_ui = proc(scene : ^Scene_Gameplay, ctx : Game_Context, ev : sapp.Event) {
        if !menu_stack_active(&scene.menu_stack) && ev.type == .KEY_DOWN && ev.key_code == .ESCAPE
        {
            menu_stack_request_push(&scene.menu_stack, Pause_Menu{})
        }
    }
}

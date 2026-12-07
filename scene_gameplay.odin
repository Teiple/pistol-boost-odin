package main

import sapp "thirdparty/sokol-odin/sokol/app"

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
    bullets       : [dynamic]Bullet,
}

SCENE_GAMEPLAY_CALLBACKS : Scene_Callbacks(^Scene_Gameplay) : {
	init = proc(scene : ^Scene_Gameplay, ctx : Game_Context) {
        scene.meshes  = make([dynamic]Mesh,   len = 0, cap = 10)
        scene.bullets = make([dynamic]Bullet, len = 0, cap = 50)
        
        menu_stack_init(&scene.menu_stack)
        
        physics_init(&scene.physics)
        arena_init(&scene.arena, &scene.physics)

        player_spawn_position := scene.arena.player_spawn_position

        player_init(&scene.player, &scene.physics, position = player_spawn_position)
        follow_camera_init(&scene.follow_camera, offset = {0, 1, 5}, smoothness = 12)

        viewport_set_clear_color(ctx.viewport, hsv(140, 0.4, 0.2))
        camera_init_default(ctx.camera)

        debug_draw_init(&scene.debug_draw)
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
        delete(scene.bullets)
    },
    update_ui = proc(scene : ^Scene_Gameplay, ctx : Game_Context) {
        if menu_stack_active(&scene.menu_stack) do ui_capture_input(ctx.ui)
        menu_stack_update_ui(&scene.menu_stack, ctx)
    },
    update_3d = proc(scene : ^Scene_Gameplay, ctx : Game_Context, dt : f32) {        
        debug_draw_begin(&scene.debug_draw)

        physics_update_3d(&scene.physics, dt)
        
        if fired, fire_mode := player_update_3d(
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
        ); fired {
            bullet_group_spawn(&scene.bullets,
                position = player_get_interpolated_position(
                    &scene.player,
                    &scene.physics,
                ),
                direction = {1, .5, 0},
            )
        }

        follow_camera_update_3d(
            follow_cam = &scene.follow_camera,
            camera     = ctx.camera,
            target_pos = player_get_interpolated_position(
                &scene.player,
                &scene.physics,
            ),
            dt = dt,
        )

        bullet_group_update_3d(&scene.bullets, dt)
    },
    draw_3d = proc(scene : ^Scene_Gameplay, ctx : Game_Context, renderer : ^Renderer) {
        arena_draw_3d(&scene.arena, renderer)
        player_draw_3d(&scene.player, &scene.physics, renderer)
        bullet_group_draw_3d(&scene.debug_draw, scene.bullets[:])
        
        debug_draw_3d(&scene.debug_draw, renderer)
    },
    input_ui = proc(scene : ^Scene_Gameplay, ctx : Game_Context, ev : sapp.Event) {
        // Open pause menu
        if !menu_stack_active(&scene.menu_stack) && ev.type == .KEY_DOWN && ev.key_code == .ESCAPE {
            menu_stack_request_push(&scene.menu_stack, Pause_Menu{})
        }
    }
}

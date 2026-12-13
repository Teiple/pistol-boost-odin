package main

import sapp "thirdparty/sokol-odin/sokol/app"
import "core:math/rand"
import "core:math"

Scene_Init :: struct {
    selected_level : int,
}

Scene_Gameplay :: struct {
    meshes          : [dynamic]Mesh,
    physics         : Physics,
    follow_camera   : Follow_Camera,
    init            : Scene_Init,
    menu_stack      : Menu_Stack,
    player          : Player,
    arena           : Arena,
    bullets         : [dynamic]Bullet,
    debug_control   : Debug_Control,
    particle_system : Particle_System,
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

        debug_control_init(&scene.debug_control, ctx)
    
        particle_system_init(&scene.particle_system)
    },
    destroy = proc(scene : ^Scene_Gameplay, ctx : Game_Context) {
        particle_system_destroy(&scene.particle_system)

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
        
        ctx := ctx
        ctx.scene_vars.debug_control = &scene.debug_control
        menu_stack_update_ui(&scene.menu_stack, ctx)
    },
    update_3d = proc(scene : ^Scene_Gameplay, ctx : Game_Context, dt : f32) {        
        physics_update_3d(&scene.physics, dt)

        // Player
        if fired, fire_mode := player_update_3d(
            &scene.player,
            ctx = {
                camera   = ctx.camera,
                viewport = ctx.viewport,
                audio    = ctx.audio,
                physics  = &scene.physics,
                mouse    = {
                    position  = ctx.mouse.position,
                    primary   = ctx.mouse.state[.Left],
                    secondary = ctx.mouse.state[.Right],
                },
                locked = scene.debug_control.free_cam_enabled || ui_input_captured(ctx.ui) ,
            },
            dt  = dt,
        ); fired {
            fire_pos, fire_dir := player_get_fire_point(&scene.player)
            muzzle_hit_res     := player_check_collision_at_muzzle(&scene.player, &scene.physics)

            bullet_count := fire_mode == .Secondary ? 4 : 1
            spread_angle := fire_mode == .Secondary ? math.to_radians_f32(10) : 0 
            speed        := fire_mode == .Secondary ?  f32(5) : f32(8) 
            for _ in 0..<bullet_count {
                fire_dir.xy = rotate_vector_2d(fire_dir.xy, rand.float32_range(-spread_angle, spread_angle))
                bullet_group_spawn_or_hit(&scene.bullets,
                    position  = fire_pos,
                    direction = fire_dir,
                    speed     = speed,
                    hit_res   = muzzle_hit_res,
                )
            } 
        }

        // Camera
        follow_camera_update_3d(
            follow_cam = &scene.follow_camera,
            camera     = ctx.camera,
            target_pos = player_get_interpolated_position(
                &scene.player,
                &scene.physics,
            ),
            dt = dt,
        )

        // Bullets
        bullet_group_update_3d(&scene.bullets, &scene.physics, dt)
        
        // Particle
        particle_system_update(&scene.particle_system, dt)

        // Debug
        debug_control_update(&scene.debug_control, ctx, dt)
    },
    draw_3d = proc(scene : ^Scene_Gameplay, ctx : Game_Context, renderer : ^Renderer) {
        arena_draw_3d(&scene.arena, renderer)
        player_draw_3d(&scene.player, &scene.physics, renderer)
        bullet_group_draw_3d(scene.bullets[:])
        particle_system_draw(&scene.particle_system, renderer)
    },
    input_ui = proc(scene : ^Scene_Gameplay, ctx : Game_Context, ev : sapp.Event) {
        // Open pause menu
        if ev.type == .KEY_DOWN && !menu_stack_active(&scene.menu_stack) {
            #partial switch ev.key_code {
            case .ESCAPE: 
                menu_stack_request_push(&scene.menu_stack, Pause_Menu{})
            case .GRAVE_ACCENT:
                menu_stack_request_push(&scene.menu_stack, Debug_Control_Menu{})
            }
        }
    },
    input_3d = proc(scene : ^Scene_Gameplay, ctx : Game_Context, ev : sapp.Event) {
        debug_control_input(&scene.debug_control, ev)
    },
}

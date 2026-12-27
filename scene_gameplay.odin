package main

import sapp "thirdparty/sokol-odin/sokol/app"
import "core:math"
import "core:math/rand"
import "core:fmt"

Gameplay_Particle_Effect :: enum {
    Muzzle,
    Bullet_Trail_Fade,
    Hit_Dust,
}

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
    bullets         : Bullets,
    debug_control   : Debug_Control,
    particle_system : Particle_System,
    effects         : [Gameplay_Particle_Effect]int,
    test_turret     : Turret,
}

SCENE_GAMEPLAY_CALLBACKS : Scene_Callbacks(^Scene_Gameplay) : {
    enrich_context = proc(scene : ^Scene_Gameplay, ctx : Game_Context) -> Game_Context {
        ctx := ctx
        ctx.scene_vars.player        = &scene.player
        ctx.scene_vars.physics       = &scene.physics
        ctx.scene_vars.debug_control = &scene.debug_control
        ctx.scene_vars.bullets       = &scene.bullets
        return ctx
    },
	init = proc(scene : ^Scene_Gameplay, ctx : Game_Context) {
        scene.meshes  = make([dynamic]Mesh, len = 0, cap = 10)
        scene.bullets = make(Bullets,       len = 0, cap = 50)
        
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
    
        scene.effects = {
            .Muzzle            = effects_muzzle(&scene.particle_system),
            .Bullet_Trail_Fade = effects_bullet_trail_fade(&scene.particle_system),
            .Hit_Dust          = effects_hit_dust(&scene.particle_system)
        }

        turret_init(&scene.test_turret, &scene.physics, {.5, 1, 0})

        for &bone in scene.test_turret.model.bones {
            fmt.println(bone.name)
        }
    },
    destroy = proc(scene : ^Scene_Gameplay, ctx : Game_Context) {
        turret_destroy(&scene.test_turret)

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
        menu_stack_update_ui(&scene.menu_stack, ctx)
    },
    update_3d = proc(scene : ^Scene_Gameplay, ctx : Game_Context, dt : f32) {        
        physics_update_3d(&scene.physics, dt)

        // Player
        fired, fire_mode := player_update_3d(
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
        )
        
        fire_position, fire_rotation, fire_direction := player_get_fire_point(&scene.player)

        // Player: Update muzzle effect transform
        {
            pos, rot, _ := player_get_interpolated_fire_point(&scene.player, &scene.physics)
            particle_system_effect_update_transform(
                ps        = &scene.particle_system,
                index     = scene.effects[.Muzzle],
                position  = pos,
                rotation  = rot,
            )
        }

        if fired {
            muzzle_hit_res := player_check_collision_at_muzzle(&scene.player, &scene.physics)

            bullet_count := fire_mode == .Secondary ? 4 : 1
            spread_angle := fire_mode == .Secondary ? math.to_radians_f32(10) : 0 
            speed        := fire_mode == .Secondary ?  f32(100) : f32(80) 
            for _ in 0..<bullet_count {
                fire_direction.xy = rotate_vector_2d(fire_direction.xy, rand.float32_range(-spread_angle, spread_angle))
                bullets_spawn_or_hit(
                    bullets   = &scene.bullets,
                    position  = fire_position,
                    direction = fire_direction,
                    config    = {
                        visual = {
                            length  = 2,
                            width   = .05,
                            texture = .Bullet, 
                        },
                        speed     = speed,
                        life_time = 5,
                    },
                    hit   = muzzle_hit_res,
                )
            } 
            particle_system_effect_play(
                ps    = &scene.particle_system,
                index = scene.effects[.Muzzle],
            )
        }

        turret_update(&scene.test_turret, ctx, dt)

        // Camera
        follow_camera_update_3d(
            follow_cam = &scene.follow_camera,
            camera     = ctx.camera,
            target_pos = player_get_interpolated_position(&scene.player, &scene.physics),
            dt         = dt,
        )

        // Bullets
        bullets_update(
            bullets = &scene.bullets,
            physics = &scene.physics,
            effects = {
                particle_system = &scene.particle_system,
                fade_effect     = {
                    effect_index  = scene.effects[.Bullet_Trail_Fade],
                    emitter_index = 0, 
                },
                hit_effect_index  = scene.effects[.Hit_Dust],
            },
            dt = dt
        )
        
        // Particle
        particle_system_update(&scene.particle_system, dt)

        // Debug
        debug_control_update(&scene.debug_control, ctx, dt)
    },
    draw_3d = proc(scene : ^Scene_Gameplay, ctx : Game_Context, renderer : ^Renderer) {
        arena_draw_3d(&scene.arena, renderer)
        player_draw_3d(&scene.player, &scene.physics, renderer)
        // bullets_draw(scene.bullets[:], &scene.particle_system)
        particle_system_draw(&scene.particle_system, renderer)
        turret_draw(&scene.test_turret, renderer)
        physics_draw_debug_shapes(&scene.physics)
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

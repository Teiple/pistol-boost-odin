package main

import sapp "thirdparty/sokol-odin/sokol/app"
import "core:fmt"

Debug_Options :: struct {
	free_cam_enabled : bool,
	b3_debug_draw    : bool,
	ai_aiming        : bool,
	invincible       : bool, //TODO
	time_scale       : Maybe(f32),
	show_fps         : bool,
}

Debug_Control :: struct {
	free_cam : Free_Camera,
	options  : Debug_Options,
	active   : Debug_Options,

	enabled  : bool,
}

debug_control_init :: proc(debug : ^Debug_Control, ctx : Game_Context) {
	free_camera_init_default(&debug.free_cam, ctx.viewport, {2, 2, 5})
}

debug_control_input_3d :: proc(debug : ^Debug_Control, ev : sapp.Event) {
	if debug.active.free_cam_enabled do free_camera_input(&debug.free_cam, ev)
}

debug_control_update_ui :: proc(debug : ^Debug_Control, ctx : Game_Context) {
	if debug.active.show_fps {
		rect, _ := ui_push_rect(
			ui     = ctx.ui,
			sizing = { 200, 48 },
			anchor = {
	            element = {  1, 0},
	            parent  = {  1, 0},
	        },
	        color  = hsv(0, s = 0, v = 0, a = .7)
		)

		ui_push_container(
			ui   = ctx.ui,
			rect = rect,
		)
		{
			defer ui_pop_container(ctx.ui)
			
			ui_push_text(
		        ui     = ctx.ui,
		        text   = fmt.tprintf("FPS: % 4.f", ctx.frame_time.average_fps),
		        anchor = {
		        	element = { .5, .5 },
		        	parent  = { .5, .5 },
		        }
		    )
		}
	}
}

debug_control_update_3d :: proc(debug : ^Debug_Control, ctx : Game_Context, dt : f32) {
	defer debug.active = debug.enabled ? debug.options : {}
	
	game_time_set_time_scale(ctx.time, .Debug_Control, debug.active.time_scale.? or_else 1)	
	if debug.active.free_cam_enabled do free_camera_update(&debug.free_cam, ctx, dt)
}
package main

import sapp "thirdparty/sokol-odin/sokol/app"

Debug_Control :: struct {
	free_cam : Free_Camera,
	
	free_cam_enabled : bool,
	invincible : bool,

	time_scale : f32,
	
	enabled  : bool,
}

debug_control_init :: proc(debug : ^Debug_Control, ctx : Game_Context) {
	free_camera_init_default(&debug.free_cam, ctx.viewport, {2, 2, 5})
	debug.time_scale = 1
}

debug_control_input :: proc(debug : ^Debug_Control, ev : sapp.Event) {
	if !debug.enabled do return
	
	if debug.free_cam_enabled do free_camera_input(&debug.free_cam, ev)
}

debug_control_update :: proc(debug : ^Debug_Control, ctx : Game_Context, dt : f32) {
	if !debug.enabled do return

	game_time_set_time_scale(ctx.time, .Debug_Control, debug.time_scale)	
	if debug.free_cam_enabled do free_camera_update(&debug.free_cam, ctx, dt)
}

package main

import "core:fmt"
import sapp "thirdparty/sokol-odin/sokol/app"
import sg "thirdparty/sokol-odin/sokol/gfx"
import sglue "thirdparty/sokol-odin/sokol/glue"
import slog "thirdparty/sokol-odin/sokol/log"

VIEWPORT_BASE_WIDTH  :: 960
VIEWPORT_BASE_HEIGHT :: 540
GAME_VERSION         :: "0.0.0"
GAME_STARTUP_SCENE   :: 
	// Scene_Editor{}
	Scene_Main_Menu{}
	// Scene_Gameplay{}
	// Scene_Preview_Particle{}

@(rodata)
narrate_script : []string = {
"Hello",
"This is a short progress report on current Pistol Boost re-implementation",
"For the fast few months I have been developing the game using the Odin programing language and the Sokol library",
"Using my previous Godot project as a reference",
}

Game :: struct {
	viewport   : Viewport,
	frame_time : Frame_Time,
	time       : Game_Time,
	camera     : Camera,
	renderer   : Renderer,
	ui         : Ui,
	audio      : Audio,

	debug_draw    : Debug_Draw,

	mouse : Mouse_Input,
	
	scene           : Scene,
	scene_callbacks : Scene_Callbacks_Any,

	pending_scene : Maybe(Scene),

	settings : Game_Settings,

	narrate  : Narrate,
}

game : Game 

@(private = "file")
game_context_make :: proc(game : ^Game) -> Game_Context {
	base_ctx : Game_Context = {
		camera     = &game.camera,
		viewport   = &game.viewport,
		mouse      = &game.mouse,
		audio      = &game.audio,
		ui         = &game.ui,
		time       = &game.time,
		frame_time = &game.frame_time,
		settings   = &game.settings,
	}

	if enrich_context := game.scene_callbacks.enrich_context; enrich_context != nil {
		return enrich_context(&game.scene, base_ctx)
	}

	return base_ctx
}

game_init :: proc() {
	sg.setup({
		environment = sglue.environment(),
		logger      =  {
			func    = slog.func
		}
	})

	game_time_init(&game.time)

	viewport_init(&game.viewport,
		base_size   = {
			VIEWPORT_BASE_WIDTH,
			VIEWPORT_BASE_HEIGHT
		},
		window_size = {
			sapp.widthf(),
			sapp.heightf(),
		},
		clear_color = VIEWPORT_DEFAULT_CLEAR_COLOR,
	)

	camera_init_default(&game.camera, {0, .2, 2}, {0, 0, 0})
	renderer_init(&game.renderer)
	audio_init(&game.audio)
	
	game.settings = settings_load()
	settings_apply_all(game.settings)

	font_configs := load_lang_font_configs(allocator = context.allocator)
	defer unload_lang_font_configs(font_configs, allocator = context.allocator)
	
	ui_init(&game.ui, font_configs, proc() -> f32 {
		return game.time.unscaled_time
	})

	mouse_init(&game.mouse)
	
	game.scene = GAME_STARTUP_SCENE
	ctx := game_context_make(&game)
	game.scene_callbacks = scene_boot(&game.scene, ctx)

	debug_draw_init(&game.debug_draw)

	brush_marshalers_init()

	narrate_init(&game.narrate, narrate_script)
}

game_update :: proc(unscaled_dt : f32) {
	frame_time_raw_update(&game.frame_time, unscaled_dt)
	
	dt 	:= game_time_raw_update(&game.time, unscaled_dt)
	ctx := game_context_make(&game)
	cbs := game.scene_callbacks
	
	debug_draw_begin(&game.debug_draw)

	// Logic update
	ui_begin(&game.ui, &game.viewport, ctx.mouse, game.settings.language)
	
	if cbs.update_ui != nil do cbs.update_ui(&game.scene, ctx)
	narrate_update(&game.narrate, ctx, dt)
	ui_push_cursor(&game.ui, position = game.mouse.position)
	
	if cbs.update_3d != nil do cbs.update_3d(&game.scene, ctx, dt)
	
	// Drawing
	viewport_begin(&game.viewport, { sapp.widthf(), sapp.heightf() })

	renderer_begin(&game.renderer, &game.camera, &game.viewport)
	if cbs.draw_3d   != nil do cbs.draw_3d(&game.scene, ctx, &game.renderer)
	if cbs.end_frame != nil do cbs.end_frame(&game.scene, ctx)
	
	debug_draw_end(&game.debug_draw, &game.renderer, game.settings.editor.grid_size)
	ui_end(&game.ui, &game.viewport)
	
	renderer_end(&game.renderer)
	viewport_end(&game.viewport)
	
	mouse_input_end(&game.mouse)
	
	// Scene switching
	if game.pending_scene != nil do game_switch_to_pending_scene(ctx)

	// Free temp allocator 
	free_all(context.temp_allocator)
}

@(private)
game_switch_to_pending_scene :: proc(ctx : Game_Context) {
	// Closing prev scene
	scene_shutdown(&game.scene, ctx)
	game.scene = game.pending_scene.?
	game.pending_scene = nil
	// Prepare new scene
	// Reset clear color, each scene can have its own clear color
	viewport_set_clear_color(&game.viewport, VIEWPORT_DEFAULT_CLEAR_COLOR)
	game.scene_callbacks = scene_boot(&game.scene, ctx)
	// Reset timescale to normal
	game_time_reset_time_scale(&game.time)
}

game_input :: proc(ev : ^sapp.Event) {
	mouse_input(&game.mouse, &game.viewport, ev^)
	ui_input(&game.ui, ev^)
	
	ctx := game_context_make(&game)
	cbs := game.scene_callbacks

	if cbs.input_ui != nil do cbs.input_ui(&game.scene, ctx, ev^)
	narrate_input(&game.narrate, ctx, ev^)

	if !ui_input_captured(&game.ui) && cbs.input_3d != nil {
		cbs.input_3d(&game.scene, ctx, ev^)
	}
}

// You should put newly created scene in here, e.g Scene_Gameplay{}, Scene_Main_Menu{}
// In case scene needs extra initial data you can add some data such as Scene_Gameplay{level = 1} for example   
game_request_switch_scene :: proc(#by_ptr uninitialized_scene : Scene){
	game.pending_scene = uninitialized_scene
}

game_destroy :: proc() {
	ctx := game_context_make(&game)
	scene_shutdown(&game.scene, ctx)
	brush_marshalers_destroy()

	ui_destroy(&game.ui)
	audio_destroy(&game.audio)
	debug_draw_destroy(&game.debug_draw)
	renderer_destroy(&game.renderer)
	camera_destroy(&game.camera)
	viewport_destroy(&game.viewport)
}

// Localization function, basically doing term translation look up
tr :: proc(term: Loc_Term, params : ..any, allocator := context.temp_allocator) -> string {
	if len(params) > 0 {
		return fmt.aprintf(loc_map[game.settings.language][term], params, allocator = allocator)
	}
	return loc_map[game.settings.language][term]
}

// Accessing modules/module data
game_audio :: proc() -> ^Audio {
	return &game.audio
}

// Utilities
game_lang_is_cjk :: proc() -> bool {
	#partial switch game.settings.language {
		case .Japanese, .Simplified_Chinese:
			return true
		case:
			return false
	}
}

game_switch_lang :: proc(lang : Language) {
	game.settings.language = lang
}

game_request_quit :: proc() {
	sapp.request_quit()
}

game_set_gamma :: proc(gamma : f32) {
	viewport_set_gamma(&game.viewport, gamma)
}

game_set_fullscreen :: proc(fullscreen : bool) {
	if sapp.is_fullscreen() == fullscreen {
		return
	} else {
		sapp.toggle_fullscreen()
	}
}

game_request_size :: proc(size : [2]f32) {
	viewport_request_size(&game.viewport, size)
}

game_save_settings :: proc() {
	settings_save(game.settings)
}

game_set_mouse_sensitivity :: proc(sensitivity: [2]f32) {
	mouse_set_sensivity(&game.mouse, sensitivity)
}

game_set_mouse_invert_y :: proc(invert_y : bool) {
	mouse_set_invert_y(&game.mouse, invert_y)
}

game_get_debug_draw :: proc() -> ^Debug_Draw {
	return &game.debug_draw
}

Pending_Action :: union($T: typeid) #no_nil {
	Pending_Action_Keep,
	Pending_Action_Clear,
	Pending_Action_Set(T),
} 

Pending_Action_Clear :: struct{}
Pending_Action_Keep  :: struct{}
Pending_Action_Set   :: struct($T: typeid) {
	value : T
}

pending_action_set :: proc(pending_action : ^Pending_Action($T), current_value: ^Maybe(T), target_value : T, forced := false) {
    // Normally, don't override existing action unless it's a clear action
    // Also don't set unless it's a different value
    _, set := pending_action.(Pending_Action_Set(T));
    if forced || (current_value^ != target_value && !set) {
        pending_action^ = {target_value}
    }
}

pending_action_clear :: proc(pending_action: ^Pending_Action($T), forced := false) {
    // Normally, don't clear existing set action (e.g. some elements in the same frame may require pending)
    _, kept := pending_action.(Pending_Action_Keep)
    if forced || kept {
	    pending_action^ = Pending_Action_Clear{}
    }
}

pending_resolve :: proc(pending_action: ^Pending_Action($T), current_value: ^Maybe(T)) -> bool {
    switch action in pending_action^ {
    case Pending_Action_Keep:
        return false // No change requested this frame
    case Pending_Action_Clear:
        current_value^ = nil
    case Pending_Action_Set(T):
        current_value^ = action.value
    }
    pending_action^ = Pending_Action_Keep{} // Reset for next frame
    return true
}

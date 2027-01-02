package main

import sapp "thirdparty/sokol-odin/sokol/app"
import ins "base:intrinsics"

Scene :: union #no_nil {
	Scene_Title,
	Scene_Main_Menu,
	Scene_Gameplay,
	Scene_Editor,
	Scene_Preview_Particle,
	Scene_Preview_Enemy,
	// more scenes will be registered here 
}

Game_Context :: struct {	 
	camera     : ^Camera,
	viewport   : ^Viewport,
	mouse      : ^Mouse_Input,
	audio      : ^Audio,
	ui         : ^Ui,
	time       : ^Game_Time,
	settings   : ^Game_Settings,
	frame_time : ^Frame_Time, 

	scene_vars : struct {
		player          : ^Player,
		physics         : ^Physics,
		debug_control   : ^Debug_Control,
		bullets         : ^Bullets,
		particle_system : ^Particle_System,
	},
}

// actually this could just be Scene_Callbacks(rawptr)
Scene_Callbacks_Any :: Scene_Callbacks(^Scene)

Scene_Callbacks :: struct($T: typeid) where
	ins.type_is_pointer(T) &&
	(
		ins.type_elem_type(T) == Scene ||
		ins.type_is_variant_of(Scene, ins.type_elem_type(T))
	)
{
	init           : proc(scene : T, ctx : Game_Context),
	update_3d      : proc(scene : T, ctx : Game_Context, dt : f32),
	update_ui      : proc(scene : T, ctx : Game_Context),
	end_frame      : proc(scene : T, ctx : Game_Context),
	draw_3d        : proc(scene : T, ctx : Game_Context, renderer : ^Renderer),
	input_3d       : proc(scene : T, ctx : Game_Context, ev : sapp.Event),
	input_ui       : proc(scene : T, ctx : Game_Context, ev : sapp.Event),
	destroy        : proc(scene : T, ctx : Game_Context),
	enrich_context : proc(scene : T, ctx : Game_Context) -> Game_Context,
}

scene_get_callbacks :: proc(scene : ^Scene) -> Scene_Callbacks_Any {
	// The reason it's parapoly is to ensure typesafety 
	convert_cbs :: proc(s : ^$T, cbs: Scene_Callbacks(^T)) -> Scene_Callbacks_Any {
		return transmute(Scene_Callbacks_Any)cbs
	}
	
	switch &s in scene {
		case Scene_Title:
			return convert_cbs(&s, SCENE_TITLE_CALLBACKS)
		case Scene_Gameplay:
			return convert_cbs(&s, SCENE_GAMEPLAY_CALLBACKS)
		case Scene_Main_Menu:
			return convert_cbs(&s, SCENE_MAIN_MENU_CALLBACKS)
		case Scene_Editor:
			return convert_cbs(&s, SCENE_EDITOR_CALLBACKS)
		case Scene_Preview_Particle:
			return convert_cbs(&s, SCENE_PREVIEW_PARTICLE_CALLBACKS)
		case Scene_Preview_Enemy:
        	return convert_cbs(&s, SCENE_PREVIEW_ENEMY_CALLBACKS)
		// assign callbacks when a new scene arrived
	}
	panic("Unreachable")
}

// These two are just for cleaner game shell really
// you could've just call the callbacks directly
@require_results
scene_boot :: proc(scene : ^Scene, ctx : Game_Context) -> Scene_Callbacks_Any {
	cbs := scene_get_callbacks(scene)	
	ctx := ctx
	
	if cbs.enrich_context != nil {
		ctx = cbs.enrich_context(scene, ctx)
	}

	if cbs.init != nil {
		cbs.init(scene, ctx)
	}
	return cbs
}

scene_shutdown :: proc(scene : ^Scene, ctx : Game_Context) {
	cbs := scene_get_callbacks(scene)
	ctx := ctx
	
	if cbs.enrich_context != nil {
		ctx = cbs.enrich_context(scene, ctx)
	}

	if cbs.destroy != nil {
		cbs.destroy(scene, ctx)
	}
}
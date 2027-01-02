package main

import "base:intrinsics"

Fsm_State :: struct($S: typeid, $D : typeid) { // usually, unit should hold a fsm
	enter          : proc(unit : ^D, ctx : Game_Context), 
	exit           : proc(unit : ^D, ctx : Game_Context), 
	update         : proc(unit : ^D, ctx : Game_Context, dt : f32) -> Maybe(S),
	physics_update : proc(unit : ^D, ctx : Game_Context, dt : f32) -> Maybe(S),
}

Fsm :: struct($S : typeid, $D : typeid)
	where intrinsics.type_is_enumerated_array([S]Fsm_State(S, D))
{
	current    : S,
	state_time : f32, // time since a state entered
	states     : ^[S]Fsm_State(S, D), // preferably rodata value
}

fsm_init :: proc(fsm : ^Fsm($S, $D), states : ^[S]Fsm_State(S, D), unit : ^D, ctx: Game_Context, initial_state : S) {
	fsm.states     = states
	fsm.current    = initial_state
	fsm.state_time = 0

	if fsm.states[fsm.current].enter != nil {
		fsm.states[fsm.current].enter(unit, ctx)
	}
}

fsm_update :: proc(fsm : ^Fsm($S, $D), unit : ^D, ctx: Game_Context, dt : f32) {
	fsm.state_time += dt

	if fsm.states[fsm.current].update != nil {
		next_state := fsm.states[fsm.current].update(unit, ctx, dt)
		if next_state != nil do fsm_switch_to(fsm, unit, ctx, next_state.?)
	}
}

fsm_physics_update :: proc(fsm : ^Fsm($S, $D), unit : ^D, ctx: Game_Context, dt : f32) {
	if fsm.states[fsm.current].physics_update != nil {
		next_state := fsm.states[fsm.current].physics_update(unit, ctx, dt)
		if next_state != nil do fsm_switch_to(fsm, unit, ctx, next_state.?)
	}
}

@(private)
fsm_switch_to :: proc(fsm : ^Fsm($S, $D), unit : ^D, ctx: Game_Context, state : S) {
	if fsm.states[fsm.current].exit != nil {
		fsm.states[fsm.current].exit(unit, ctx)
	}
	
	fsm.current    = state
	fsm.state_time = 0

	if fsm.states[fsm.current].enter != nil {
		fsm.states[fsm.current].enter(unit, ctx)
	}
}
package main

import sapp "thirdparty/sokol-odin/sokol/app"
import "core:fmt"
import "core:time"
import "core:math"

Narrate :: struct {
	current_sentence_index : int,
	current_max_char_count : f32,
	script                 : []string,
	showing                : bool,
	last_show_time         : f32,
}

narrate_init :: proc(nar : ^Narrate, script: []string) {
	nar.script = script
}

narrate_update :: proc(nar : ^Narrate, ctx : Game_Context, dt : f32) {
	if !nar.showing do return

	ui := ctx.ui

	nar.current_max_char_count += 100 * ctx.time.unscaled_dt
	max_char_count : int = min(
		len(nar.script[nar.current_sentence_index]),
		cast(int)nar.current_max_char_count,
	)

	rect, _ := ui_push_rect(
		ui     = ui,
		sizing = { Percent{1}, 100 },
		anchor = {
			element = { 1, 1 },
			parent  = { 1, 1 },
			offset  = { 0, math.lerp(100, f32(0), math.clamp((ctx.time.unscaled_time - nar.last_show_time) / .1, 0, 1))}
		},
		color = hsv(0, v = .1, a = .96),
	)

	ui_push_container(ui, rect)
	{
		defer ui_pop_container(ui)
		
		ui_push_text(
			ui             = ui,
			text           = nar.script[nar.current_sentence_index],//[:max_char_count], //[:nar.current_max_index],
			padding        = 16,
			anchor         = {
				element = {.5, 0},
				parent  = {.5, 0},
			},
			text_alignment = .5,
			max_visible_characters = max_char_count,
		)

		ui_push_text(
			ui             = ui,
			text           = fmt.tprintf("%v/%v", nar.current_sentence_index + 1, len(nar.script)),
			padding        = 16,
			anchor         = {
				element = { 1, 1 },
				parent  = { 1, 1 },
			},
			text_alignment = .5, 
		)
	}
}

narrate_input :: proc(nar : ^Narrate, ctx : Game_Context, ev : sapp.Event) {
	if ev.modifiers & sapp.MODIFIER_CTRL == 0 && ev.type == .KEY_DOWN {
		#partial switch ev.key_code {
		case .Z:
			nar.showing = true 
			if nar.current_sentence_index > 0 {
				nar.current_sentence_index -= 1
				nar.last_show_time = ctx.time.unscaled_time
				nar.current_max_char_count = 0
			}
		case .C:
			nar.showing = true
			if nar.current_sentence_index < len(nar.script) - 1 {
				nar.current_sentence_index += 1
				nar.last_show_time = ctx.time.unscaled_time
				nar.current_max_char_count = 0
			}
		case .X:
			nar.showing = !nar.showing
			nar.last_show_time = ctx.time.unscaled_time
			nar.current_max_char_count = 0
		}
	}
}
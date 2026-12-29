package main

import sapp "thirdparty/sokol-odin/sokol/app"
import "core:fmt"
import "core:time"
import "core:math"

@(rodata)
narrate_script : []string = {
"Hello!", // Start at main menu scene
"This is a short progress report on current Pistol Boost re-implementation",
"For the fast few months I have been developing the game using the Odin programing language and the Sokol library",
"Using my previous Godot project as a reference",
"Here is a quick look at the current gameplay", // Start new game
"The player doesn't have a health bar, neither this turret. The work on turret AI logic has barely started",
// Pause the game by setting timescale to 0 inside the debug control, then enable free cam
"The longest time spent so far was on the renderer", // Panning around the scene
"I had to learned some concepts from sokol gfx, which is an thin abstraction ontop of popular graphics APIs such as OpenGL, Vulkan and Metal",
"By now I mostly understood how to setup pipelines, shaders, preparing buffers, bindings, uniforms, etc.",
"Additionally I'm using glTF2 (by Pawel82S) to load some .glb files",// Pan to the pistol model and the turret
"For physics and audio, I'm using Box3D and Miniaudio respectively", // Unpause the game to demo the physics ny jumping on platforms, firing to make sounds
"They are all vendor C libraries that had official Odin bindings",
"Along the way, I made a scene system. A scene is where everything happens. Scenes can be switched back and forth with proper initialization and clean up",
"This current scene is Scene_Gameplay, where the main arena combat happens",
"The first scene you already saw, is Scene_Main_Menu", // Exit to main menu
"The menu are all in immediate-mode, each element get drawn on the screens every frame",
"There is no texture batching yet, so it's not quite optimal. Interleaving of texts and rects can incur more draw calls",
"Another scene is Scene_Editor, which is my ammature brush-based level editor. Inspired by Trenchbroom", // Enter level editor
"Right now there were only a few brush types: Box, Slope and Spawner", // Click on each one on the level
"On the right is the Inspector, which exposes some brush properties",  // Open the inspector for Box, Slope
"Brushes can be moved around and extended in axis-aligned directions", // Try dragging and extend some boxes and slopes
"Undo/Redo is currently working by storing the entire layout of map for simplicity", // Undo the above mofication
"This spawner is currently for player initial position", // Click on the one spawner
"The map after editing will be saved as .json file, then be read from Scene_Gameplay", // Make some changes, back to main menu, enter gameplay and show the changed layouts
"Beside the level editor, I also set up some preview scenes for particle effects and the enemy colliders", // After this open the particle effect preview
"The particle system are very basic in term of configuration. It can only do simple bursts at the moment", // After this open the particle effect preview
"But I has optimized the system to batch particles with the same texture into groups, then used instancing to draw each group in one single draw call",
"For colliders setup, since I didn't have hot reloading setup or Godot's intuitive CollsionShape gizmos", // Change to the enemy preview scene 
"I'm polling a .json configuration file every 0.2s to get some what a live-update upon saving", // Switch to Sublime Text, editing the collider file and turn back to view
"I will improve the overall editor tools in the future, but right now I want to focus on the core gameplay implementation",
"Unfortunately that is the end of the report",
"Right now, I am focusing on basically complete the turret, the most basic enemy of the game",
"I took some lessons from my previous projects to not over-architect my system for things it wouldn't immediately needed",
"The source code and the development of the game is completely open on Github right now, link in description",
"Hope you enjoy the video",
"I hope you hear your thoughts if you have any. Have a nice day!",
}

Narrate :: struct {
	current_sentence_index : int,
	current_max_char_count : f32,
	script                 : []string,
	showing                : bool,
	last_show_time         : f32,
}

narrate_init :: proc(nar : ^Narrate) {
	nar.script = narrate_script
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
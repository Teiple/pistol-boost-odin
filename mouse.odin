package main

import sapp "thirdparty/sokol-odin/sokol/app"

Mouse_Button_State :: enum u8 {
    None,
    Pressed,
    Released,
    Down,
}

Mouse_Button :: enum u8 {
    Left,
    Middle,
    Right,
}

// confined mouse, never escape window
Mouse_Input :: struct {
    state        : [Mouse_Button]Mouse_Button_State,
    position     : [2]f32, // relative to the viewport 
    delta        : [2]f32, // relative to the viewport
    sensitivity  : [2]f32,
    scroll       : [2]f32,
    invert_y     : bool,
    mouse_locked : bool,
}

mouse_init :: proc(mouse : ^Mouse_Input) {
    // we implement our virtual mouse since sokol does not ultilize
    // platform specific window manager's mouse constraints to make confined
    // mouse mode as oppose to, for example, Godot
    sapp.lock_mouse(true)
    mouse.mouse_locked = true
}

mouse_input :: proc(mouse : ^Mouse_Input, vp : ^Viewport, ev : sapp.Event) {    
    //HOTFIX: Press Ctrl + Space to escape cursor lock 
    if ev.type == .KEY_DOWN && ev.key_code == .M {
        mouse.mouse_locked = !mouse.mouse_locked
        sapp.lock_mouse(mouse.mouse_locked)
    }

    if ev.type == .FOCUSED {
        mouse.mouse_locked = true
        sapp.lock_mouse(true)
        return
    }

    if !mouse.mouse_locked do return

    if ev.type == .MOUSE_MOVE {
        // Accumlate not replace the mouse.delta here, since there may be more than 1 input 
        // call for one frame 
        move_delta     := viewport_get_viewport_mouse_delta(vp, mouse.sensitivity * {ev.mouse_dx, ev.mouse_dy * (mouse.invert_y ? -1 : 1)})
        mouse.delta    += move_delta 
        mouse.position += move_delta
        mouse.position  = viewport_confine_mouse_pos(vp, mouse.position)
    }

    if ev.type == .MOUSE_SCROLL {
        mouse.scroll += {ev.scroll_x, ev.scroll_y} 
    }

    #partial switch ev.type {
        case .MOUSE_DOWN:
            #partial switch ev.mouse_button {
                case .LEFT  : mouse.state[.Left]   = .Pressed
                case .RIGHT : mouse.state[.Right]  = .Pressed
                case .MIDDLE: mouse.state[.Middle] = .Pressed
            }
            audio_play_sound(game_audio(), .Ui_Mouse_Click)
        case .MOUSE_UP:
            #partial switch ev.mouse_button {
                case .LEFT  : mouse.state[.Left]   = .Released
                case .RIGHT : mouse.state[.Right]  = .Released
                case .MIDDLE: mouse.state[.Middle] = .Released
            }
    }
}

mouse_set_sensivity :: proc(mouse : ^Mouse_Input, sensitivity : [2]f32) {
    mouse.sensitivity = sensitivity
}

mouse_set_invert_y :: proc(mouse : ^Mouse_Input, invert_y : bool) {
    mouse.invert_y = invert_y
}

mouse_input_end :: proc(mouse : ^Mouse_Input) {
    for &mb in mouse.state {
        if mb == .Pressed {
            mb = .Down
        } else if mb == .Released {
            mb = .None
        }
    }
    mouse.delta  = 0
    mouse.scroll = 0
}

mouse_is_inside_rect :: proc(mouse : ^Mouse_Input, rect : [4]f32) -> bool {
    mouse_pos := mouse.position

    return mouse_pos.x >= rect.x && mouse_pos.x <= rect.x + rect.z &&
        mouse_pos.y >= rect.y && mouse_pos.y <= rect.y + rect.w
}

mouse_state_inside_rect :: proc(mouse : ^Mouse_Input, rect : [4]f32, mouse_button : Mouse_Button) -> Mouse_Button_State {
    is_hovered := mouse_is_inside_rect(mouse, rect)

    if !is_hovered do return .None

    return mouse.state[mouse_button]
}
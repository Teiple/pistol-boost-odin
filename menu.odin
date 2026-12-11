package main

import "core:math"
import "core:fmt"
import ins "base:intrinsics"



Menu :: union {
    Main_Menu,
    Pause_Menu,
    Settings_Menu,
    Quit_Confirm_Popup_Menu,
    Language_Menu,
    Graphics_Menu,
    Controls_Menu,
    Audio_Menu,
    Debug_Control_Menu,
}

Ui_Rect_Mouse_State :: enum u8 {
    None,
    Pressed,
    Hovered,
    Clicked,
}

Ui_Rect_Result :: struct {
    rect        : [4]f32,
    mouse_state : Ui_Rect_Mouse_State
}

Menu_Callbacks_Any :: Menu_Callbacks(^Menu)

Menu_Callbacks :: struct($T : typeid) where
    ins.type_is_pointer(T) &&
	(
		ins.type_elem_type(T) == Menu ||
		ins.type_is_variant_of(Menu, ins.type_elem_type(T))
	)
{
    update_ui : proc(menu: T, ctx: Game_Context) -> Menu_Result,
    open      : proc(menu: T, ctx: Game_Context),
    close     : proc(menu: T, ctx: Game_Context),    
}

menu_get_callbacks :: proc(menu : ^Menu) -> Menu_Callbacks_Any {
    convert_cbs :: proc(menu : ^$T, cbs : Menu_Callbacks(^T)) -> Menu_Callbacks_Any {
        return transmute(Menu_Callbacks_Any)cbs
    }

    switch  &m in menu {
    case Main_Menu:
        return convert_cbs(&m, MAIN_MENU_CALLBACKS)
    case Pause_Menu:
        return convert_cbs(&m, PAUSE_MENU_CALLBACKS)
    case Settings_Menu:
        return convert_cbs(&m, SETTINGS_MENU_CALLBACKS)
    case Quit_Confirm_Popup_Menu:
        return convert_cbs(&m, QUIT_CONFIRM_POPUP_MENU_CALLBACKS)
    case Language_Menu:
        return convert_cbs(&m, LANGUAGE_MENU_CALLBACKS)
    case Graphics_Menu:
        return convert_cbs(&m, GRAPHICS_MENU_CALLBACKS)
    case Controls_Menu:
        return convert_cbs(&m, CONTROLS_MENU_CALLBACKS)
    case Audio_Menu:
        return convert_cbs(&m, AUDIO_MENU_CALLBACKS)
    case Debug_Control_Menu:
        return convert_cbs(&m, DEBUG_CONTROL_MENU_CALLBACKS)
    }
    
    panic("Unreachable")
}

Menu_Stack :: struct {
    menu_callbacks : Menu_Callbacks_Any,  
    stack          : [dynamic]Menu,
    pending_push   : Menu,
    pending_pop    : bool,
}

Menu_Result :: struct {
    next_menu : Menu,
    close     : bool,
}

menu_stack_top :: proc(menu_stack : ^Menu_Stack) -> ^Menu {
    return len(menu_stack.stack) > 0 ? &menu_stack.stack[len(menu_stack.stack) - 1] : nil
}

menu_stack_active :: proc(menu_stack : ^Menu_Stack) -> bool {
    return len(menu_stack.stack) > 0
}

menu_stack_init :: proc(menu_stack : ^Menu_Stack) {
    menu_stack.stack = make([dynamic]Menu, 0, 8)
}

menu_stack_update_ui :: proc(menu_stack : ^Menu_Stack, ctx : Game_Context) {
    if update_cb := menu_stack.menu_callbacks.update_ui; update_cb != nil {
        res := update_cb(menu_stack_top(menu_stack), ctx)
        
        if res.close {
            menu_stack_pop_menu(menu_stack, ctx)
        } else if res.next_menu != nil {
            menu_stack_push_menu(menu_stack, res.next_menu, ctx)
        }
    } else {
        // Menu transition
        if menu_stack.pending_pop {
            menu_stack_pop_menu(menu_stack, ctx)
            menu_stack.pending_pop = false 
        }
        if menu_stack.pending_push != nil {
            menu_stack_push_menu(menu_stack, menu_stack.pending_push, ctx)
            menu_stack.pending_push = nil
        }
    }
}

menu_stack_destroy :: proc(menu_stack : ^Menu_Stack) {
    delete(menu_stack.stack)
}

menu_stack_request_push :: proc(menu_stack : ^Menu_Stack, menu : Menu) {
    menu_stack.pending_push = menu
}

// menu_stack_request_pop :: proc(menu_stack : ^Menu_Stack) {
//     menu_stack.pending_pop = true
// }

@(private = "file")
menu_stack_push_menu :: proc(menu_stack : ^Menu_Stack, menu : Menu, ctx : Game_Context) {
    append(&menu_stack.stack, menu)
    
    top := menu_stack_top(menu_stack)
    menu_stack.menu_callbacks = menu_get_callbacks(top)
    
    if open_cb := menu_stack.menu_callbacks.open; open_cb != nil {
        open_cb(top, ctx)
    }
}

@(private = "file")
menu_stack_pop_menu :: proc(menu_stack : ^Menu_Stack, ctx : Game_Context) {
    top := menu_stack_top(menu_stack)

    if close_cb := menu_stack.menu_callbacks.close; close_cb != nil {
        close_cb(top, ctx)
    }
    
    pop(&menu_stack.stack)

    if len(menu_stack.stack) > 0 {
        menu_stack.menu_callbacks = menu_get_callbacks(menu_stack_top(menu_stack))
    } else {
        menu_stack.menu_callbacks = {}
    }
}

// mainly used for language selection
Raw_Term :: struct {
    raw      : string,
    language : Language, 
}

Menu_Term :: union {
    Loc_Term,
    Raw_Term,
    string,
}

Menu_Item :: struct {
    id   : Ui_Id,
    term : Menu_Term, 
}

Menu_Item_Options :: struct($T: typeid) {
    item_id   : string, 
    item_term : Loc_Term, 
    options   : union {
        [T]Loc_Term,
        [T]string, // always English, there is no usecase for other languages yet
    }
}

Raw_Term_Enum_Array :: struct($T : typeid) {
    labels   : [T]string,
    language : Language
}

@(private)
menu_get_hovered_text_color :: proc(is_hovered : bool, is_active : bool, primary_hue : f32 = 140) -> [4]f32 {
    return is_hovered ? (is_active ? hsv(primary_hue, .5, .3) : hsv(primary_hue, .1, .1)) : (is_active ? hsv(primary_hue, .5, 1) : hsv(primary_hue, .8, .8))
}

menu_helper_item_options :: proc(
    ui            : ^Ui,
    item          : Menu_Item_Options($T),
    
    current_value : T,
    is_active     : bool,
    anchor        : Anchor,
    
    item_height   : f32,
) -> (new_value : T, changed : bool) where ins.type_is_enum(T) || ins.type_is_integer(T) {
    is_hovered := false
    rect, clicked := ui_push_rect(
        ui,
        sizing      = { Percent{1}, item_height },
        anchor      = anchor,
        interactive = {
            id            = item.item_id,
            hovered_color = hsv(140, .5, 1),
            is_hovered    = &is_hovered,
        },
    )

    ui_push_container(ui, rect)
    {
        defer ui_pop_container(ui)
    
        ui_push_text(
            ui,
            text   = tr(item.item_term),
            anchor = { element = {0, .5}, parent = {0, .5}, offset = {8, 0} },
            color  = menu_get_hovered_text_color(is_hovered, is_active),
        )

        opt_string: string
        switch opts in item.options {
            case [T]Loc_Term:
                opt_string = tr(opts[current_value])
            case [T]string:
                opt_string = opts[current_value]
        }

        ui_push_text(
            ui,
            text   = opt_string,
            anchor = { element = {1, .5}, parent = {1, .5}, offset = {-8, 0} },
            color  = menu_get_hovered_text_color(is_hovered, is_active, 50),            
        )

        if clicked || is_active {
            if ui_key_pressed(ui, .Right) || ui_accept_pressed(ui) || clicked {
                return enum_next(current_value), true
            } else if ui_key_pressed(ui, .Left) {
                return enum_prev(current_value), true
            }
        }
    }

    return
}


menu_helper_item_toggle :: proc(
    ui            : ^Ui,
    item_id       : string,
    item_term     : Menu_Term,
    
    current_value : bool,
    is_active     : bool,

    sizing        : [2]Sizing,
    anchor        : Anchor,
    
    on_term       : Menu_Term,
    off_term      : Menu_Term,
) -> (new_value : bool, changed : bool) {
    is_hovered := false
    rect, clicked := ui_push_rect(
        ui,
        sizing      = sizing,
        anchor      = anchor,
        interactive = {
            id            = item_id,
            hovered_color = hsv(140, 0.5, 1),
            is_hovered    = &is_hovered,
        },
    )

    ui_push_container(ui, rect)
    {
        defer ui_pop_container(ui)
    
        item_text := menu_term_helper_begin(ui, item_term)
        ui_push_text(
            ui,
            text   = item_text,
            anchor = { element = {0, .5}, parent = {0, .5}, offset = {8, 0} },
            color  = menu_get_hovered_text_color(is_hovered, is_active),
        )
        menu_term_helper_end(ui)

        opt_text := current_value ? menu_term_helper_begin(ui, on_term) : menu_term_helper_begin(ui, off_term)
        ui_push_text(
            ui,
            text   = opt_text,
            anchor = { element = {1, .5}, parent = {1, .5}, offset = {-8, 0} },
            color  = menu_get_hovered_text_color(is_hovered, is_active, 50),
        )
        menu_term_helper_end(ui)

        if clicked || is_active {
            if ui_key_pressed(ui, .Right) || ui_accept_pressed(ui) || clicked {
                return !current_value, true
            } else if ui_key_pressed(ui, .Left) {
                return !current_value, true
            }
        }
    }

    return
}

menu_helper_item_spinner :: proc(
    ui : ^Ui,

    item_id   : string,
    item_term : Loc_Term,

    current_value : $T,
    min           : T,
    max           : T,
    step          : T,

    is_active   : bool,
    anchor      : Anchor,
    item_height : f32,

    format      : string,

    allocator   := context.temp_allocator
) -> (new_value : T, changed : bool) where ins.type_is_numeric(T) {
    current_value := math.clamp(current_value, min, max)

    is_hovered := false
    rect, clicked := ui_push_rect(
        ui,
        sizing      = { Percent{1}, item_height },
        anchor      = anchor,
        interactive = {
            id            = item_id,
            hovered_color = hsv(140, 0.5, 1),
            is_hovered    = &is_hovered,
        },
    )

    ui_push_container(ui, rect)
    {
        defer ui_pop_container(ui)
    
        ui_push_text(
            ui,
            text   = tr(item_term),
            anchor = { element = {0, .5}, parent = {0, .5}, offset = {8, 0} },
            color  = menu_get_hovered_text_color(is_hovered, is_active),
        )

        val_string := fmt.aprintf(format, current_value, allocator = allocator)

        ui_push_text(
            ui,
            text   = val_string,
            anchor = { element = {1, .5}, parent = {1, .5}, offset = {-8, 0} },
            color  = menu_get_hovered_text_color(is_hovered, is_active, 50),
        )

        if clicked || is_active {
            if ui_key_pressed(ui, .Right) || ui_accept_pressed(ui) || clicked {
                new_value := current_value + step
                if new_value > max {
                    new_value = min
                }
                return new_value, new_value != current_value
            } else if ui_key_pressed(ui, .Left) {
                new_value := current_value - step
                if new_value < min {
                    new_value = max
                }
                return new_value, new_value != current_value
            }
        }
    }

    return
}


menu_helper_item_progress_bar :: proc(
    ui : ^Ui,

    item_id   : string,
    item_term : Loc_Term,

    current_value : $T,
    min           : T,
    max           : T,
    step          : T,

    total_bar_width   : f32,

    left_control_id  : Ui_Id,
    right_control_id : Ui_Id,
    bar_id           : Ui_Id,

    is_active   : bool,
    anchor      : Anchor,
    item_height : f32,

    format      : string,

    allocator   := context.temp_allocator
) -> (new_value : T, changed : bool) where ins.type_is_numeric(T) {
    current_value := math.clamp(current_value, min, max) 

    is_hovered := false
    rect, _ := ui_push_rect(
        ui,
        sizing      = { Percent{1}, item_height },
        anchor      = anchor,
        interactive = {
            id            = item_id,
            hovered_color = hsv(140, 0.5, 1),
            is_hovered    = &is_hovered,
        },
    )

    ui_push_container(ui, rect)
    {
        defer ui_pop_container(ui)
        
        // Label
        ui_push_text(
            ui,
            text   = tr(item_term),
            anchor = { element = {0, .5}, parent = {0, .5}, offset = {8, 0} },
            color  = menu_get_hovered_text_color(is_hovered, is_active),
        )

        // Progress bar
        bar_rect, _ := ui_push_rect(
            ui,
            sizing = {total_bar_width, Percent{1}},
            anchor = {element = {1, .5}, parent = {1, .5}},
        )

        ui_push_container(ui, bar_rect)
        {
            defer ui_pop_container(ui)
            
            control_width :: 32

            control_sizing : [2]Sizing : {control_width, control_width}

            // Bar
            full_bar_width := total_bar_width - control_width * 2
            // (Backdrop)
            ui_push_rect(
                ui,
                sizing = {full_bar_width, Percent{1}},
                anchor = {element = {0, .5}, parent = {0, .5}, offset = {control_width, 0}},
                color  = hsv(140, .5, .3),
                interactive = {id = bar_id}
            )
            // (Progress bar)
            ui_push_rect(
                ui,
                sizing = {full_bar_width * f32(current_value) / f32(max - min), Percent{1}},
                anchor = {element = {0, .5}, parent = {0, .5}, offset = {control_width, 0}},
                color  = hsv(140),
            )

            // Left control 
            left_control_hovered := false
            left_control_rect, left_control_clicked := ui_push_rect(
                ui,
                sizing = control_sizing,
                anchor = {element = {0, .5}, parent = {0, .5}},
                // color  = hsv(140, .5, 1),
                interactive = {
                    id            = left_control_id,
                    hovered_color = hsv(140, 1, .4),
                    is_hovered    = &left_control_hovered
                },
            )

            ui_push_container(ui, left_control_rect)
            {
                defer ui_pop_container(ui)

                ui_push_rect(
                    ui,
                    sizing = {Percent{1}, Percent{1}},
                    anchor = {element = {.5, .5}, parent = {.5, .5}},
                    icon   = .Minus,
                    color  = left_control_hovered || !is_hovered ? hsv(140, .5, 1) : hsv(140, .1, .1)
                )
            }

            // Right control 
            right_control_hovered := false
            right_control_rect, right_control_clicked := ui_push_rect(
                ui,
                sizing = control_sizing,
                anchor = {element = {1, .5}, parent = {1, .5}},
                interactive = {
                    id            = right_control_id,
                    hovered_color = hsv(140, 1, .4),
                    is_hovered    = &right_control_hovered,
                },
            )

            ui_push_container(ui, right_control_rect)
            {
                defer ui_pop_container(ui)

                ui_push_rect(
                    ui,
                    sizing = control_sizing,
                    anchor = {element = {.5, .5}, parent = {.5, .5}},
                    icon   = .Plus,
                    color  = right_control_hovered || !is_hovered ? hsv(140, .5, 1) : hsv(140, .1, .1)
                )
            }
            
            if (is_active && (ui_key_pressed(ui, .Right) || ui_accept_pressed(ui))) || right_control_clicked {
                new_value := current_value + step
                if new_value > max {
                    new_value = max
                }
                return new_value, new_value != current_value
            } else if (is_active && ui_key_pressed(ui, .Left)) || left_control_clicked {
                new_value := current_value - step
                if new_value < min {
                    new_value = min
                }
                return new_value, new_value != current_value
            }
        }
    }

    return
}

menu_helper_calculate_footer_layout :: proc(
    item_index    : int,
    item_count    : int,
    footer_height : f32 = 42,
    mid_btn_witdh : f32 = 200,
) -> (sizing : [2]Sizing, anchor : Anchor, text_anchor : Anchor) {
    sizing.y = footer_height
    if item_count == 1 {
        sizing.x    = Percent{1}
        anchor      = { element = {0, 1}, parent = {0, 1} }
        text_anchor = { element = {.5, .5}, parent = {.5, .5} }
    } else if item_count >= 2 {
        mid_btn_count        := f32(item_count - 2) 
        mid_btn_total_width  := mid_btn_count * mid_btn_witdh

        // Two ends
        if item_index == 0 {
            sizing.x = Percent_Offset{.5, -mid_btn_total_width * .5}
            anchor      = { element = {0, 1},   parent = {0, 1} }
            text_anchor = { element = {1, .5},  parent = {1, .5} }
        } else if item_index == item_count - 1 {
            sizing.x = Percent_Offset{.5, -mid_btn_total_width * .5}
            anchor      = { element = {1, 1}, parent = {1, 1} }
            text_anchor = { element = {0, .5},  parent = {0, .5} }
        } else {
            // Middle small buttons
            mid_index  := f32(item_index) - 1

            sizing.x = mid_btn_witdh
            anchor = {
                element = {0, 1},
                parent = {0.5, 1},
                offset = {mid_index * mid_btn_witdh - .5 * mid_btn_total_width, 0}
            }
            text_anchor = { element = {.5, .5},  parent = {.5, .5} }
        }
    } 
    return
}

menu_helper_label_menu :: proc(
    ctx              : Game_Context,
    current_item     : ^$T,
    items            : [T]Menu_Item,
    anchor           : Anchor = {
        parent  = {.5, .5},
        element = {.5, .5},
    },
    item_size        : [2]f32 = { 300, 32 },
    vertical_pad     : f32    = 32,
    background_color : bool   = false,
) -> (selected_option : T, selected : bool) where ins.type_is_enum(T)
{
    ui        := ctx.ui
    spacing   :: 4
    opt_count := cast(f32)len(T)

    // option container
    pad_rect, _ := ui_push_rect(
        ui     = ui,
        color  = background_color ? hsv(140, .5, .1) : 0,
        sizing = {
            item_size.x,
            item_size.y * opt_count + (opt_count - 1) * spacing + vertical_pad * 2,
        },
        anchor = anchor,  
    )

    ui_push_container(ui, pad_rect)
    {
        defer ui_pop_container(ui)

        inner_rect, _ := ui_push_rect(
            ui     = ui,
            sizing = { Percent{1}, Percent_Offset{1, -vertical_pad} },
            anchor = { offset = {0, vertical_pad}}
        )
        ui_push_container(ui, inner_rect)
        {
            defer ui_pop_container(ui)

            item_anchor : Anchor

            for item, item_enum in items {
                is_hovered := false
                rect, is_clicked := ui_push_rect(
                    ui          = ui,
                    sizing      = { item_size.x, item_size.y },
                    anchor      = item_anchor,
                    interactive = {
                        id            = item.id,
                        hovered_color = hsv(140, .5, 1),
                        is_hovered    = &is_hovered,
                    }
                )

                is_clicked ||= ui_accept_pressed(ui) && item_enum == current_item^

                if is_clicked {
                    selected_option = item_enum
                    selected        = true
                    
                    audio_play_sound(ctx.audio, .Ui_Click)
                }

                ui_push_container(ui, rect)
                {
                    defer ui_pop_container(ui)

                    text := menu_term_helper_begin(ui, item.term)
                    defer menu_term_helper_end(ui)

                    ui_push_text(
                        ui     = ui,
                        text   = text,
                        anchor = {
                            element = {.5, .5},
                            parent  = {.5, .5} 
                        },
                        color  = menu_get_hovered_text_color(is_hovered, item_enum == current_item^)
                    )
                }

                item_anchor.offset.y += rect.w + spacing
            }
        }
    }

    // Input
    if ui_key_pressed(ui, .Down) {
        current_item^ = enum_next(current_item^)
    }

    if ui_key_pressed(ui, .Up) {
        current_item^ = enum_prev(current_item^)
    }
    
    return
}

menu_term_helper_begin :: proc(ui : ^Ui, term : Menu_Term) -> (text: string) {
    ui.builder.prev_lang = ui.language
    lang : Language

    switch variant in term {
    case string:
        text = variant
        lang = .English
    case Raw_Term:
        text = variant.raw
        lang = variant.language
    case Loc_Term:
        text = tr(variant)
        lang = ui.language
    }

    if lang != ui.language {
        ui_set_lang(ui, lang)
    }

    return
}

menu_term_helper_end :: proc(ui : ^Ui) {
    if ui.builder.prev_lang != ui.language {
        ui_set_lang(ui, ui.builder.prev_lang)
    }
}

menu_helper_back_button :: proc(
    ui             : ^Ui,
    id             : Ui_Id,
    label          : Menu_Term,
    text_alignment : f32 = 0.5,
) -> (is_clicked : bool) {
    is_hovered := false
    rect, clicked := ui_push_rect(                
        ui,
        sizing      = { Percent{1}, 42},
        anchor      = { element = {0, 1}, parent = {0, 1}},
        interactive = {
            id            = id,
            hovered_color = hsv(140, .5, 1),
            is_hovered    = &is_hovered,
        }
    )

    ui_push_container(ui, rect)
    {
        defer ui_pop_container(ui)

        anchor : Anchor = {
            element = text_alignment,
            parent  = text_alignment,
        }

        text := menu_term_helper_begin(ui, label) 
        text_rect := ui_push_text(
            ui,
            text        = text,
            anchor      = anchor,
            color       = is_hovered ? hsv(140, .1, .1) : hsv(140, .8, .8),
        )
        menu_term_helper_end(ui)

        ui_push_container(ui, text_rect)
        {
            defer ui_pop_container(ui)
            
            ui_push_rect(
                ui,
                icon   = .Left_Arrow,
                sizing = { 32, 32 },
                anchor = { element = {1, .5}, parent = {0, .5}, offset = {-8, 0}},
                color  = is_hovered ? hsv(140, .1, .1) : hsv(140, .8, .8),
            )
        }
    }

    return clicked
}


Quit_Confirm_Popup_Menu :: struct{
    current_item     : bool,
}

QUIT_CONFIRM_POPUP_MENU_CALLBACKS : Menu_Callbacks(^Quit_Confirm_Popup_Menu) : {
    update_ui = proc(m : ^Quit_Confirm_Popup_Menu, ctx : Game_Context) -> (res : Menu_Result) {
        yes, is_clicked := menu_helper_confirmation(
            ctx.ui,
            current_item     = &m.current_item,
            yes_id           = "quit_confirm_popup_menu:yes",
            no_id            = "quit_confirm_popup_menu:no",
            message          = .Exit_Confirmation,
            yes_label        = .Yes,
            no_label         = .No,
        )

        if is_clicked {
            if yes {
                game_request_quit()
            } else {
                res.close = true
            }
        }


        if ui_cancel_pressed(ctx.ui) {
            res.close = true   
        }

        return
    },
}

menu_helper_confirmation :: proc(
    ui               : ^Ui,
    message          : Loc_Term,
    yes_label        : Loc_Term,
    no_label         : Loc_Term,
    yes_id           : Ui_Id,
    no_id            : Ui_Id,
    current_item     : ^bool,
) -> (yes : bool, is_clicked : bool) {
    size       : [2]f32= {400, 200}
    padding    :: 16
    opt_height :: 32

    rect, _ := ui_push_rect(                
        ui,
        color  = hsv(140, .5, .1),
        sizing = { size.x, size.y},
        anchor = { element = {.5, .5}, parent = {.5, .5}, offset = {0, -20}},
    )

    ui_push_container(ui, rect)
    {
        defer ui_pop_container(ui)
        
        inner_rect, _ := ui_push_rect(                
            ui,
            sizing = { size.x - 2 * padding, size.y - 2 * padding},
            anchor = { offset = padding },
        )

        ui_push_container(ui, inner_rect)
        {
            defer ui_pop_container(ui)
            
            // Content rect
            content_rect, _ := ui_push_rect(                
                ui,
                sizing = { Percent{1}, size.y - 2 * padding - opt_height},
            )
            
            ui_push_container(ui, content_rect)
            {
                defer ui_pop_container(ui)
                
                ui_push_text(
                    ui,
                    text    = tr(message),
                    anchor  = { element = {.5, .5}, parent = {.5, .5} },
                    color   = hsv(140, 1, 0.8),
                )
            }

            // Yes/No rects
            yes_hovered := false
            yes_rect, yes_clicked := ui_push_rect(                
                ui,
                sizing      = { Percent{.5}, opt_height},
                anchor      = { element = {0, 1}, parent = {0, 1}},
                interactive = {
                    id            = yes_id,
                    hovered_color = hsv(140, .5, 1),
                    is_hovered    = &yes_hovered,
                }
            )

            yes_clicked ||= ui_accept_pressed(ui) && current_item^ == true

            ui_push_container(ui, yes_rect)
            {
                defer ui_pop_container(ui)

                ui_push_text(
                    ui,
                    text    = tr(yes_label),
                    anchor  = { element = {.5, .5}, parent = {.5, .5} },
                    color   = menu_get_hovered_text_color(yes_hovered, current_item^),
                )
            }

            no_hovered := false
            no_rect, no_clicked := ui_push_rect(                
                ui,
                sizing      = { Percent{.5}, opt_height},
                anchor      = { element = {0, 1}, parent = {.5, 1}},
                interactive = {
                    id            = no_id,
                    hovered_color = hsv(140, .5, 1),
                    is_hovered    = &no_hovered,
                }
            )

            no_clicked ||= ui_accept_pressed(ui) && current_item^ == false
            
            ui_push_container(ui, no_rect)
            {
                defer ui_pop_container(ui)

                ui_push_text(
                    ui,
                    text    = tr(no_label),
                    anchor  = { element = {.5, .5}, parent = {.5, .5} },
                    color   = menu_get_hovered_text_color(no_hovered, !current_item^)
                )
            }

            is_clicked = yes_clicked || no_clicked
            yes        = yes_clicked
        }
    }

    // Input
    if ui_key_pressed(ui, .Left) || ui_key_pressed(ui, .Right) {
        current_item^ = !current_item^
    }

    return
}

menu_helper_settings_footer :: proc(
    ui               : ^Ui,
    menu             : ^$T/Settings_Sub_Menu($S),
    is_focused       : bool,
    settings         : ^$U,
    settings_default : U,
    back_id          : string,
    defaults_id      : string,
) -> (should_close : bool) {
    current_item       := menu.current_footer_item
    small_button_width :: 200
    
    items : [dynamic; len(Settings_Footer_Item)]Settings_Footer_Item = {
        .Back
    }

    has_changed_from_default := settings^ != settings_default
    
    if has_changed_from_default {
        append(&items, .Defaults)
    }

    // Clamp current option
    {
        item_exist := false
        for it in items {
            if current_item == it {
                item_exist = true
                break
            }
        }
        
        if !item_exist {
            current_item = items[len(items) - 1]
            menu.current_footer_item = current_item
        }
    }

    for item, index in items {
        sizing, anchor, text_anchor := menu_helper_calculate_footer_layout(index, len(items))
        is_active   := is_focused && current_item == item
        is_selected := ui_accept_pressed(ui)  && is_active

        switch item {
            case .Back:
                is_hovered := false
                rect, is_clicked := ui_push_rect(
                    ui, sizing, anchor,
                    interactive = {
                        id            = back_id,
                        hovered_color = hsv(140, 0.5, 1),
                        held_color    = hsv(140, 0.5, 0.5),
                        is_hovered    = &is_hovered,
                    }
                )

                if is_clicked || is_selected {
                    game_save_settings()
                    should_close = true
                }

                ui_push_container(ui, rect)
                {
                    defer ui_pop_container(ui)
                    text_rect := ui_push_text(
                        ui,
                        text   = tr(.Back),
                        anchor = text_anchor,
                        color  = menu_get_hovered_text_color(is_hovered, is_active),
                        padding = 32,
                    )

                    ui_push_container(ui, text_rect)
                    {
                        defer ui_pop_container(ui)
                        
                        ui_push_rect(
                            ui,
                            icon   = .Left_Arrow,
                            sizing = { 32, 32 },
                            anchor = { element = {1, .5}, parent = {0, .5}, offset = {-8 + 32, 0}},
                            color  = menu_get_hovered_text_color(is_hovered, is_active),
                        )
                    }
                }
            case .Defaults:
                is_hovered := false
                rect, is_clicked := ui_push_rect(
                    ui,
                    sizing = sizing,
                    anchor = anchor,
                    interactive = {
                        id            = defaults_id,
                        hovered_color = hsv(140, 0.5, 1),
                        is_hovered    = &is_hovered,
                    }
                )

                if is_clicked || is_selected {
                    settings^ = settings_default
                    settings_apply(settings^)
                }

                ui_push_container(ui, rect)
                {
                    defer ui_pop_container(ui)
                    ui_push_text(
                        ui,
                        text   = tr(.Defaults),
                        anchor = text_anchor,
                        color  = menu_get_hovered_text_color(is_hovered, is_active),
                        padding = 32,
                    )
                }
        }
    }

    // Input
    if is_focused {
        idx := 0
        for it, i in items {
            if it == menu.current_footer_item {
                idx = i
                break
            }
        }

        if ui_key_pressed(ui, .Right) || ui_key_pressed(ui, .Down) {
            menu.current_footer_item = items[(idx + 1) % len(items)]
        }
        if ui_key_pressed(ui, .Left) || ui_key_pressed(ui, .Up) {
            menu.current_footer_item = items[(idx - 1 + len(items)) % len(items)]
        }
    }

    return
}
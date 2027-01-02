package main

Debug_Control_Menu :: struct {
    // why am i empty? 
}

DEBUG_CONTROL_MENU_CALLBACKS : Menu_Callbacks(^Debug_Control_Menu) : {
    open = proc(menu : ^Debug_Control_Menu, ctx : Game_Context) {
        game_time_set_time_scale(ctx.time, .Debug_Control_Menu, 0)
    },
    close = proc(menu : ^Debug_Control_Menu, ctx : Game_Context) {
        game_time_set_time_scale(ctx.time, .Debug_Control_Menu, 1)
    },
    update_ui = proc(menu : ^Debug_Control_Menu, ctx : Game_Context) -> (res : Menu_Result) {
        ui := ctx.ui
        debug_control := ctx.scene_vars.debug_control
        assert(debug_control != nil) 

        rect, _ := ui_push_rect(
            ui     = ui,
            sizing = {300, Percent{1}},
            color  = hsv(140, .5, .1),
        )

        ui_push_container(ui, rect)
        menu_list : {
            defer ui_pop_container(ui)

            layout := ui_layout_begin(ui, .Vertical, pad = {16, 32}, gap = 16)
            
            ui_push_layout_text(
                ui     = ui,
                layout = &layout,
                text   = "DEBUG MENU",
            )

            res.close = menu_helper_back_button(
                ui    = ui,
                id    = "debug_menu:back",
                label = "Close",
            ) || ui_cancel_pressed(ui) || ui_key_pressed(ui, .Grave_Accent)

            item_height :: 42

            ui_push_checkbox(
                ui    = ui,
                id    = "debug_menu:enabled",
                text  = "Enable Debug",
                value = &debug_control.enabled,
                slot  = ui_reserve_slot(&layout, item_height),
                background_color = false,
            )

            if !debug_control.enabled do break menu_list

            ui_push_checkbox(
                ui    = ui,
                id    = "debug_menu:free_cam",
                text  = "Free Cam",
                value = &debug_control.options.free_cam_enabled,
                slot  = ui_reserve_slot(&layout, item_height),
                background_color = false,
            )

            ui_push_checkbox(
                ui    = ui,
                id    = "debug_menu:ai_aiming",
                text  = "AI Aiming",
                value = &debug_control.options.ai_aiming,
                slot  = ui_reserve_slot(&layout, item_height),
                background_color = false,
            )

            ui_push_checkbox(
                ui    = ui,
                id    = "debug_menu:b3_debug_draw",
                text  = "Box3D Debug Draw",
                value = &debug_control.options.b3_debug_draw,
                slot  = ui_reserve_slot(&layout, item_height),
                background_color = false,
            )

            time_scale_on := debug_control.options.time_scale != nil
            ui_push_checkbox(
                ui    = ui,
                id    = "debug_menu:time_scale_on",
                text  = "Time Scale?",
                value = &time_scale_on,
                slot  = ui_reserve_slot(&layout, item_height),
                background_color = false,
            )

            if time_scale_on {
                debug_control.options.time_scale = debug_control.options.time_scale.? or_else 1

                if new_value, changed := ui_push_spinner(
                    ui              = ui,
                    id              = "debug_menu:time_scale",
                    up_control_id   = "debug_menu:time_scale:up",
                    down_control_id = "debug_menu:time_scale:down",
                    label           = "Time Scale",
                    min_val         = 0,
                    max_val         = 5,
                    step            = .1,
                    label_width     = 160,
                    value           = debug_control.options.time_scale.?,
                    slot            = ui_reserve_slot(&layout, item_height),
                    background_color = false,
                ); changed {
                    debug_control.options.time_scale = new_value
                }
            } else {
                debug_control.options.time_scale = nil
            }

            ui_push_checkbox(
                ui    = ui,
                id    = "debug_menu:show_fps",
                text  = "Show FPS",
                value = &debug_control.options.show_fps,
                slot  = ui_reserve_slot(&layout, item_height),
                background_color = false,
            )
        }

        return
    },
}
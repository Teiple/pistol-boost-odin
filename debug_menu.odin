package main

Debug_Menu :: struct {
    enabled : bool
}

DEBUG_MENU_CALLBACKS : Menu_Callbacks(^Debug_Menu) : {
    update_ui = proc(menu : ^Debug_Menu, ctx : Game_Context) -> (res : Menu_Result) {
        ui := ctx.ui
        rect, _ := ui_push_rect(
            ui     = ui,
            sizing = {300, Percent{1}},
            color  = hsv(140, .5, .1),
        )

        ui_push_container(ui, rect)
        {
            defer ui_pop_container(ui)

            layout := ui_layout_begin(ui, .Vertical, pad = {0, 32})
            
            ui_push_layout_text(
                ui     = ui,
                layout = &layout,
                text   = "DEBUG MENU",
            )

            res.close = menu_helper_back_button(
                ui    = ui,
                id    = "debug_menu:back",
                label = "Close",
            ) || ui_cancel_pressed(ui)

            item_height :: 32

            slot := ui_reserve_slot(&layout, item_height)
            menu_helper_item_toggle(
                ui            = ui,
                item_id       = "debug_menu:enabled",
                item_term     = "Enable Debug",
                current_value = false,  
                is_active     = false,  
                sizing        = {slot.size.x, slot.size.y},
                anchor        = slot.anchor,
                on_term       = "On",  
                off_term      = "Off",  
            )
        }

        return
    },
}
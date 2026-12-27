package main 

import "core:os"
import "core:fmt"
import "core:encoding/json"

CONFIG_DIR       :: "."
CONFIG_FILE      :: "config.json"
CONFIG_FILE_PATH := CONFIG_DIR + "/" + CONFIG_FILE

Game_Settings :: struct #all_or_none {
    graphics : Graphics_Settings,
    controls : Controls_Settings,
    language : Language, 
    audio    : Audio_Settings,
    editor   : Editor_Settings,
}

GAME_SETTINGS_DEFAULT :: Game_Settings {
    graphics = GRAPHICS_SETTINGS_DEFAULT,
    language = LANGUAGE_DEFAULT,
    controls = CONTROLS_SETTINGS_DEFAULT,
    audio    = AUDIO_SETTINGS_DEFAULT,
    editor   = DEFAULT_EDITOR_SETTINGS,
}

LANGUAGE_DEFAULT :: Language.English

Graphics_Settings :: struct {
    resolution : Resolution,
    fullscreen : bool,
    gamma      : f32,
}

Resolution :: enum u8 {
    Resolution_480x270,
    Resolution_640x360,
    Resolution_960x540,
    Resolution_960x960,
    Resolution_1280x720,
    Resolution_1366x768,
}

GRAPHICS_SETTINGS_DEFAULT : Graphics_Settings : {
    resolution = .Resolution_1366x768,
    fullscreen = true,
    gamma      = 1,
}

@(rodata)
resolution_map : [Resolution][2]f32 = {
    .Resolution_480x270  = {480, 270},
    .Resolution_640x360  = {640, 360},
    .Resolution_960x540  = {960, 540},
    .Resolution_960x960  = {960, 960},
    .Resolution_1280x720 = {1280, 720},
    .Resolution_1366x768 = {1366, 768},
}

Audio_Settings :: struct {
    master_volume : f32,
    music_volume  : f32,
    sound_volume  : f32,
}

AUDIO_SETTINGS_DEFAULT : Audio_Settings : {
    master_volume = 1,
    music_volume  = 1,
    sound_volume  = 1,
}

Controls_Settings :: struct {
    horizontal_sensitivity : i32,
    vertical_sensitivity   : i32,
    invert_y               : bool,
}

CONTROLS_SETTINGS_DEFAULT :: Controls_Settings {
    horizontal_sensitivity = 3,
    vertical_sensitivity   = 3,
    invert_y               = false,
}

settings_save :: proc(settings : Game_Settings, allocator := context.allocator) {
    if !os.exists(CONFIG_DIR) {
        err := os.make_directory_all(CONFIG_DIR)
        if err != nil {
            fmt.eprintfln("Cannot create directory %v for save file", CONFIG_DIR)
            return
        }   
    }

    config_data, marshal_err := json.marshal(
        settings,
        {
            use_enum_names = true,
            pretty         = true,
        },
        allocator = allocator,
    )
    defer delete(config_data, allocator)

    if marshal_err != nil {
        fmt.eprintfln("Error marshalling game setting: %v", marshal_err)
    } else {
        save_err := os.write_entire_file(CONFIG_FILE_PATH, config_data)
        if save_err != nil {
            fmt.eprintfln("Error saving game setting: %v", save_err)
        }
    }
}

settings_load :: proc(allocator := context.allocator) -> (settings : Game_Settings) {
    if !os.exists(CONFIG_FILE_PATH) {
        return GAME_SETTINGS_DEFAULT
    }
    
    config_data, load_err := os.read_entire_file(CONFIG_FILE_PATH, allocator = allocator)
    defer delete(config_data, allocator)

    if load_err != nil {
        fmt.eprintfln("Error loading game setting: %v", load_err)
        return
    }

    unmarshal_err := json.unmarshal(config_data, &settings, allocator = allocator)

    if unmarshal_err != nil {
        fmt.eprintfln("Error unmarshalling game setting: %v", unmarshal_err)
        return
    }

    return settings
}

settings_apply :: proc {
    settings_apply_graphics,
    settings_apply_language,
    settings_apply_controls,
    settings_apply_audio,
}

settings_apply_all :: proc(settings : Game_Settings){
    settings_apply(settings.graphics)
    settings_apply(settings.language)
    settings_apply(settings.controls)
    settings_apply(settings.audio)
}

settings_apply_graphics :: proc(config : Graphics_Settings) {
    game_set_fullscreen(config.fullscreen)
    game_request_size(resolution_map[config.resolution])
    game_set_gamma(config.gamma)
}

settings_apply_language :: proc(lang : Language) {
    game_switch_lang(lang)
}

settings_apply_controls :: proc(controls : Controls_Settings) {
    game_set_mouse_sensitivity({
        cast(f32)controls.horizontal_sensitivity,
        cast(f32)controls.vertical_sensitivity,
    })
    game_set_mouse_invert_y(controls.invert_y)
}

settings_apply_audio :: proc(audio : Audio_Settings) {
    audio_apply_master_volume(game_audio(), audio.master_volume)
    audio_apply_sound_volume(game_audio(),  audio.sound_volume)
    audio_apply_music_volume(game_audio(),  audio.music_volume)
}
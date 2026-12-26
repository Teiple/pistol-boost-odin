package main

import "core:fmt"
import "core:os"
import "core:time"
import "core:encoding/json"

JSON_WATCH_INTERVAL :: .2

Json_Watch :: struct($T: typeid) {
    path       : string,
    last_write : time.Time,
    timer      : f32,
}

json_watch_poll :: proc(watch : ^Json_Watch($T), dt: f32, allocator := context.allocator) -> (new_value : T, changed: bool) {
    assert(len(watch.path) > 0, "Path is empty")

    watch.timer += dt
    
    if watch.timer < JSON_WATCH_INTERVAL do return
    
    watch.timer = 0
    mod_time, err := os.last_write_time_by_name(watch.path)
    
    if err != os.ERROR_NONE {
        fmt.panicf("Cannot read modification time on file \"%v\", error: %v", watch.path, err)
    }
    
    if mod_time == watch.last_write do return

    bytes, read_err := os.read_entire_file(watch.path, allocator = allocator)
    defer delete(bytes, allocator = allocator)

    if read_err != nil do return

    parsed: T
    if json.unmarshal(bytes, &parsed, allocator = allocator) == nil {
        watch.last_write = mod_time
        return parsed, true
    }
    return
}
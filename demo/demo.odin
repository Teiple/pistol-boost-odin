package demo

import "core:fmt"

test :: proc(array: [$N]f32) {
    fmt.println(N)
}

main :: proc() {
    test({
        12, 3, 7, 8
    })
}
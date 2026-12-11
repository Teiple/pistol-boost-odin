package demo

import "core:fmt"

draw :: proc() -> []f32{
	values := [?]f32 {
		1, 2, 3, 5, 6
	}
	return values[:]
}

main :: proc() {
	fmt.println(draw)
}
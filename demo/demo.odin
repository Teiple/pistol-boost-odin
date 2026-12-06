package demo

import "core:fmt"

hello_world :: proc($N: int) {
	arr : [N]int = {
		1, 2, 3, 4, 5, 6, 7
	}
	fmt.println(arr)
}

main :: proc() {
	hello_world(7)
}
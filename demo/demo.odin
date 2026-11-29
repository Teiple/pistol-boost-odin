package demo

import "core:fmt"

main :: proc() {
	for i in 0..<5 {
		defer fmt.println("Hello ", i)
		if i == 3 do continue
	}
}
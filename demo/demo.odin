package demo

import "core:reflect"
import "core:fmt"

main :: proc() {
	a : union {f32, string} = "hello world"
	t := reflect.union_variant_typeid(a)
	fmt.println(t)
}
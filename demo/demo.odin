package demo

import "../json"
import "core:os"

Test_Union :: union {
	Named_1,
	Named_2,
	Named_3
}

Named_1 :: struct {
	hello : string,
}

Named_2 :: struct {}

Named_3 :: struct {
	world : i32
}

main :: proc() {
	test  : Test_Union = Named_3 { world = 4 }
	bytes, m_err := json.marshal(test, opt = {
	    use_enum_names = true,
	    pretty         = true,
	})
	sav_err := os.write_entire_file("test.json", bytes)
}
package main
import "core:math/linalg"

Turret :: struct {
	model    : Model,
	position : [3]f32,
	rotation : quaternion128,
}

turret_init :: proc(turret : ^Turret, allocator := context.allocator) {
	model_init_from_glb(&turret.model, #load("assets/models/turret.glb"), allocator = allocator)

	turret.position = {0.5, 1, 0}
	turret.rotation = euler_degrees_to_quat({0, 90, 0})
}

turret_update :: proc(turret : ^Turret) {
	model_update_bone_by_name(&turret.model, "head", 0, euler_degrees_to_quat({
		0, 30, 0
	}))
    model_calculate_hierachy(&turret.model)
}


turret_destroy :: proc(turret : ^Turret) {
    model_destroy(&turret.model)
}

turret_draw :: proc(turret : ^Turret, renderer : ^Renderer) {
	body_mat := linalg.matrix4_translate_f32(turret.position) * linalg.matrix4_from_quaternion(turret.rotation)
	// renderer_draw_model(renderer, turret.model, body_mat)
	renderer_draw_model(renderer, turret.model, body_mat, wireframe = false, tint = 1)
	renderer_draw_model(renderer, turret.model, body_mat, wireframe = true,  tint = .2)
}
package main

import "core:math/rand"
import sg "thirdparty/sokol-odin/sokol/gfx"

MAX_PARTICLES :: 200

Particle_System :: struct {
	particles : [dynamic; MAX_PARTICLES]Particle,
	bindings  : sg.Bindings,
}

Particle_Effect :: struct {
	// emitter : []Particle_Emitter,
}

Particle :: struct {
	color     : [4]f32,
	velocity  : [3]f32,
	position  : [3]f32,
	size      : f32,
	life_time : f32,
	texture   : Texture_Id, // TODO: generalize to material -> texture
}

Particle_GPU_Instance :: struct {
	color  : [4]f32,
	center : [2]f32,
	size   : f32,
}

particle_system_init :: proc(ps : ^Particle_System) {
	// // a fixed 4 vertices at unit size
	// quad_vertices := [4][2]f32 {
	// 	{-.5, -.5}, {-.5, .5}, {.5, .5}, {.5, -.5}
	// }
	// ps.bindings.vertex_buffers[0] = sg.make_buffer({
	//     usage = { vertex_buffer = true }, // non transient - persistant
	//     data  = {
	//     	ptr  = &quad_vertices,
	//     	size = size_of(quad_vertices),
	//     },	
	// })
	// // We update the instance every frame to this buffer
	// ps.bindings.vertex_buffers[1] = sg.make_buffer({
	//     usage = { vertex_buffer = true, write_transient = true }
	//     size  = size_of(Particle_GPU_Instance) * MAX_PARTICLES,
	// })	
}

particle_system_destroy :: proc(ps : ^Particle_System) {
}

particle_system_update :: proc(ps : ^Particle_System, dt : f32) {
	gravity :: 10

	// update life time
	#reverse for &p, i in ps.particles {
		p.velocity  -= {0, gravity * dt, 0}
		p.position  += p.velocity * dt
		p.life_time -= dt
		if p.life_time < 0 {
			unordered_remove(&ps.particles, i)
		}
	}
}

particle_system_draw :: proc(ps : ^Particle_System, renderer : ^Renderer) {

}

particle_system_emit_particles :: proc(ps : ^Particle_System, position : [3]f32, count : int) {
	for i in 0..<count {
		append(&ps.particles, {
			velocity  = { rand.float32_range(-5, 5), 5, rand.float32_range(-5, 5)}, 
			position  = position,
			life_time = 1, 
		})
	}
}

// particle_system_draw :: proc(ps : ^Particle_System, renderer : ^Renderer) {
// 	for &p in ps.particles {
// 		debug_draw_push_sphere(
// 			draw     = debug_draw_current(),
// 			position = p.position,
// 			radius   = .1,
// 			color    = hsv(200), 
// 		)	
// 	}
// }	
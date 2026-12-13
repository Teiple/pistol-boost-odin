package main

import "core:math/rand"
import "core:slice"
import "core:fmt"
import sg "thirdparty/sokol-odin/sokol/gfx"

MAX_PARTICLES :: 1000

Particle_Texture_Id :: enum u8 {
	Glow,
}

@(rodata)
particle_texture_ids := [Particle_Texture_Id]Texture_Id {
	.Glow = .Glow,
}

Particle_System :: struct {
	particles : [dynamic; MAX_PARTICLES]Particle,
	particle_gpu_instances : [dynamic; MAX_PARTICLES]Particle_Gpu_Instance,
	
	bindings : sg.Bindings,
	sampler  : sg.Sampler,
	view     : sg.View,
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
	texture   : Particle_Texture_Id, // TODO: generalize to material -> texture
}

Particle_Gpu_Instance :: struct {
	color  : [4]f32,
	center : [3]f32,
	size   : f32,
}

particle_system_init :: proc(ps : ^Particle_System) {
	// a fixed 4 vertices at unit size
	quad_vertices := [4][2]f32 {
		{-.5, -.5}, {-.5, .5}, {.5, .5}, {.5, -.5}
	}
	
	ps.bindings.vertex_buffers[0] = sg.make_buffer({
	    usage = { vertex_buffer = true }, // non transient - persistant
	    data  = {
	    	ptr  = &quad_vertices,
	    	size = cast(uint)slice.size(quad_vertices[:]),
	    },
	})
	// We update the instance every frame to this buffer
	ps.bindings.vertex_buffers[1] = sg.make_buffer({
	    usage = { vertex_buffer = true, write_transient = true },
	    size  = size_of(Particle_Gpu_Instance) * MAX_PARTICLES,
	})

	quad_indices := [6]u16 { 0, 1, 2, 0, 2, 3 }

	ps.bindings.index_buffer = sg.make_buffer({
	    usage = { index_buffer = true },
	    data  = {
	    	ptr  = &quad_indices,
	    	size = cast(uint)slice.size(quad_indices[:]),
	    },
	})

	ps.view    = sg.make_view({
        texture = { image = sg_placeholder_image }
    })
    ps.sampler = sg.make_sampler({})

    ps.bindings.views[0]    = ps.view
    ps.bindings.samplers[0] = ps.sampler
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

particle_system_emit_particles :: proc(ps : ^Particle_System, position : [3]f32, count : int) {
	for i in 0..<count {
		append(&ps.particles, {
			velocity  = { rand.float32_range(-5, 5), 5, rand.float32_range(-5, 5)}, 
			position  = position,
			size      = rand.float32_range(.1, .2),
			color     = hsv(rand.float32_range(0, 360)),
			life_time = 1,
			texture   = .Glow,
		})
	}
}

particle_system_draw :: proc(ps : ^Particle_System, renderer : ^Renderer) {
	// Nothing to draw, on debug mode sg panics when draw with zero size buffer
	if len(ps.particles) == 0 do return
	
	// a very cool way to use counting sort to sort and batch particle by texture
	// which will reduce bindings switch
	// Prepare the ranges on the particle_gpu_instances that we would drop the groups onto
	count   : [Particle_Texture_Id]int
	offsets : [Particle_Texture_Id]int

	for &p in ps.particles {
		count[p.texture] += 1 
	}

	total := 0
	for id in Particle_Texture_Id {
		offsets[id] += total
		total       += count[id]
	}

	assert(total > 0)
	resize(&ps.particle_gpu_instances, length = total)

	write_indices := offsets // a value copy, we need offsets for batch later
	for &p in ps.particles {
		ps.particle_gpu_instances[write_indices[p.texture]] = Particle_Gpu_Instance {
			center = p.position,
			color  = p.color,
			size   = p.size,
		}
		// reuse offsets array as counter
		write_indices[p.texture] += 1
	}

	// upload the batched buffer
	sg.write_buffer_transient({
        dst = { buffer = ps.bindings.vertex_buffers[1] },
        src = { data =
        	{
        		ptr  = raw_data(&ps.particle_gpu_instances),
        		size = cast(uint)slice.size(ps.particle_gpu_instances[:])
        	}
        },
    })

	for offset, id in offsets {
		ps.bindings.views[0] = renderer_get_texture_view(renderer, particle_texture_ids[id])
		renderer_draw_bindings(
	    	renderer       = renderer,
	    	bindings       = ps.bindings,
	    	index_count    = 6,
	    	pipeline       = .Particle_Alpha_Blend,
	    	instance_count = count[id],
	    )
	}
}
package main

import "core:math/rand"
import "core:slice"
import "core:fmt"
import "core:math/linalg"
import "core:math"
import sg "thirdparty/sokol-odin/sokol/gfx"

MAX_PARTICLES :: 1000
MAX_EMITTERS  :: 100

Particle_Texture_Id :: enum u8 {
	Glow,
}

@(rodata)
particle_texture_ids := [Particle_Texture_Id]Texture_Id {
	.Glow = .Glow,
}

Particle_System :: struct {
	particle_gpu_instances : [dynamic; MAX_PARTICLES]Particle_Gpu_Instance,
	particle_effects       : [dynamic]Particle_Effect,

	bindings : sg.Bindings,
	sampler  : sg.Sampler,
	view     : sg.View,
}

Particle_Effect :: struct {
	emitters : []Particle_Emitter,
}

// All ranges are inclusive at both ends
Particle_Emitter :: struct {
	config : struct {
		direction     : [3]f32,
		color         : [4]f32,
		burst_rate    : [2]i32,
		emission_rate : [2]f32,
		size          : [2]f32,
		speed         : [2]f32,
		life_time     : [2]f32,
		spread_angle  : f32,
		gravity       : f32,
		strech_size   : f32,
		time_scale    : f32,
		duration      : f32,
		looping       : bool,		
	},

	particles    : [dynamic]Particle,
	
	remaining_time : f32,
}

Particle :: struct {
	color       : [4]f32,
	velocity    : [3]f32,
	position    : [3]f32,
	size        : f32,
	life_time   : f32,
	strech_size : f32,
	texture     : Particle_Texture_Id, // TODO: generalize to material -> texture
}

Particle_Gpu_Instance :: struct {
	color       : [4]f32,
	center      : [3]f32,
	velocity    : [3]f32,
	size        : f32,
	strech_size : f32,
}

particle_system_rand_range_float :: proc(range: [2]f32) -> f32 {
	if range.x == range.y do return range.x
	return rand.float32_range(range.x, range.y)
}

particle_system_rand_range_int :: proc(range: [2]i32) -> i32 {
	if range.x == range.y do return range.x
	return rand.int32_range(range.x, range.y + 1)
}

particle_system_effect_play :: proc(ps : ^Particle_System, effect : ^Particle_Effect, position : [3]f32) {
	for &emitter in effect.emitters {
		particle_system_emitter_play(ps, &emitter, position)
	}
}

particle_system_emitter_play :: proc(ps : ^Particle_System, emitter : ^Particle_Emitter, position : [3]f32){
	forward := emitter.config.direction
	up_ref  := abs(forward.y) < 0.99 ? [3]f32{0, 1, 0} : [3]f32{1, 0, 0}
	right   := linalg.normalize(linalg.cross(up_ref, forward))
	up      := linalg.cross(forward, right)
	
	cos_max := math.cos(math.to_radians(emitter.config.spread_angle))
	
	for i in 0..<particle_system_rand_range_int(emitter.config.burst_rate) {
		cos_theta  := rand.float32_range(cos_max, 1.0)
	    sin_theta  := math.sqrt(1.0 - cos_theta * cos_theta)
	    phi        := rand.float32_range(0, math.TAU)
	    
	    spread_direction := right   * (math.cos(phi) * sin_theta) +
	                        up      * (math.sin(phi) * sin_theta) +
	                        forward * cos_theta

		append(&emitter.particles, Particle {
			velocity    = spread_direction * particle_system_rand_range_float(emitter.config.speed), 
			position    = position,
			size        = particle_system_rand_range_float(emitter.config.size),
			color       = emitter.config.color,
			life_time   = particle_system_rand_range_float(emitter.config.life_time),
			texture     = .Glow,
			strech_size = emitter.config.strech_size,
		})
	}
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
	
	for effect in ps.particle_effects {
		for &emitter in effect.emitters  {
			#reverse for &p, i in emitter.particles {
				p.velocity  -= {0, gravity * dt, 0}
				p.position  += p.velocity * dt
				p.life_time -= dt
				if p.life_time < 0 {
					unordered_remove(&emitter.particles, i)
				}
			}		
		}	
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
			center      = p.position,
			color       = p.color,
			size        = p.size,
			strech_size = p.strech_size,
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
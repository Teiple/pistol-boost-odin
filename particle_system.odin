package main

import "core:math/rand"
import "core:slice"
import "core:fmt"
import "core:math/linalg"
import "core:math"
import sg "thirdparty/sokol-odin/sokol/gfx"

MAX_PARTICLES :: 1000
MAX_EMITTERS  :: 1000

// Parapoly for type-safety and type hint sake
Particle_System_Range :: struct($T: typeid) {
	offset : int,
	length : int,
}

Particle_Texture_Id :: enum u8 {
	Glow,
}

@(rodata)
particle_texture_ids := [Particle_Texture_Id]Texture_Id {
	.Glow = .Glow,
}

Keyframe :: struct($T: typeid) {
	time  : f32,
	value : T,
}

Gradient_Keyframe :: Keyframe([4]f32)

Particle_System :: struct {
	pool : struct {
		emitters  : [dynamic]Particle_Emitter,
		effects   : [dynamic]Particle_Effect,
		gradients : [dynamic]Gradient_Keyframe,
	},

	bindings : sg.Bindings,
	sampler  : sg.Sampler,
	view     : sg.View,

	gpu_instancing : struct {
		instances : [dynamic; MAX_PARTICLES]Particle_Gpu_Instance,
		
		batching : struct { // for particle view bathing 
			offsets : [Particle_Texture_Id]int,
			count   : [Particle_Texture_Id]int,
		}
	}
}

Particle_Effect :: struct {
	emitters  : Particle_System_Range(Particle_Emitter),
	gradients : Particle_System_Range(Gradient_Keyframe), 
}

Particle_Emitter_Config_Color :: union {
	[4]f32,
	Particle_System_Range(Gradient_Keyframe), 
}

Particle_Emitter_Config_Scale_Over_Lifetime :: union {
	[4]f32,
	Particle_System_Range(Gradient_Keyframe), 
}

// All ranges are inclusive at both ends
Particle_Emitter :: struct {
	config : struct {
		direction      : [3]f32,
		
		color : Particle_Emitter_Config_Color,
		
		burst_rate     : [2]i32,
		emission_rate  : [2]f32,
		size_initial   : [2]f32,
		size_ramp      : Directional_Ease,
		speed          : [2]f32,
		life_time      : [2]f32,
		spread_angle   : f32,
		gravity        : f32,
		stretch_size   : f32,
		pivot_offset   : [2]f32,
		time_scale     : Maybe(f32),
		duration       : f32,
		looping        : bool,		
	},

	particles    : [dynamic]Particle,
	
	remaining_time : f32,
}

Particle :: struct {
	color             : [4]f32,
	velocity          : [3]f32,
	position          : [3]f32,
	size_initial      : f32,
	size              : f32,
	life_time_initial : f32,
	life_time         : f32,
	stretch_size      : f32,
	texture           : Particle_Texture_Id, // TODO: generalize to material -> texture
}

Particle_Gpu_Instance :: struct {
	color        : [4]f32,
	center       : [3]f32,
	velocity     : [3]f32,
	size         : f32,
	stretch_size : f32,
	pivot_offset : [2]f32,
}

particle_system_rand_range_float :: proc(range: [2]f32) -> f32 {
	if range.x == range.y do return range.x
	return rand.float32_range(range.x, range.y)
}

particle_system_rand_range_int :: proc(range: [2]i32) -> i32 {
	if range.x == range.y do return range.x
	return rand.int32_range(range.x, range.y + 1)
}

particle_system_effect_play :: proc(ps : ^Particle_System, index : int, position : [3]f32) {
	effect := &ps.pool.effects[index]
	for &emitter in ps.pool.emitters[effect.emitters.offset:][:effect.emitters.length] {
		particle_system_emitter_play(ps, &emitter, position)
	}
}

particle_system_validate_gradient :: proc(gradient : []Gradient_Keyframe) {
	assert(len(gradient) >= 2)
	assert(gradient[0].time == 0)
	assert(gradient[len(gradient) - 1].time == 1)
	for i in 1..<len(gradient) {
		assert(gradient[i].time > gradient[i-1].time)
	}	
}

particle_system_sample_gradient :: proc(gradient : []Gradient_Keyframe, sample_time : f32) -> [4]f32 {
	for i in 1..<len(gradient) {
		if gradient[i].time >= sample_time {
			return linalg.lerp(
				gradient[i-1].value,
				gradient[i  ].value,
				(sample_time - gradient[i-1].time) / (gradient[i].time - gradient[i-1].time)
			)
		}
	}
	panic("Unreachable")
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

	    particle_color : [4]f32
	    switch variant in emitter.config.color {
		case [4]f32:
			particle_color = variant
		case Particle_System_Range(Gradient_Keyframe):
			particle_color = particle_system_sample_gradient(
				ps.pool.gradients[variant.offset:][:variant.length],
				rand.float32_range(0, 1),
			)
		}

		size_initial      := particle_system_rand_range_float(emitter.config.size_initial)
		life_time_initial := particle_system_rand_range_float(emitter.config.life_time)

		append(&emitter.particles, Particle {
			velocity          = spread_direction * particle_system_rand_range_float(emitter.config.speed), 
			position          = position,
			size_initial      = size_initial,
			size              = size_initial,
			color             = particle_color,
			life_time_initial = life_time_initial,
			life_time         = life_time_initial,
			texture           = .Glow,
			stretch_size      = emitter.config.stretch_size,
		})
	}
}

particle_system_push_emitters :: proc(ps : ^Particle_System, emitters : ..Particle_Emitter) -> (range : Particle_System_Range(Particle_Emitter)) {
	range.offset = len(ps.pool.emitters)
	append(&ps.pool.emitters, ..emitters)
	range.length  = len(ps.pool.emitters) - range.offset
	return range
}

particle_system_push_gradient :: proc(ps : ^Particle_System, gradient : ..Gradient_Keyframe) -> (range : Particle_System_Range(Gradient_Keyframe)) {
	particle_system_validate_gradient(gradient)
	range.offset = len(ps.pool.gradients)
	append(&ps.pool.gradients, ..gradient)
	range.length  = len(ps.pool.gradients) - range.offset
	return range
}

particle_system_push_effect :: proc(ps : ^Particle_System, effect : Particle_Effect) -> int {
	append(&ps.pool.effects, effect)
	return len(ps.pool.effects) - 1
}

particle_system_init :: proc(ps : ^Particle_System) {
	ps.pool.effects  = make([dynamic]Particle_Effect,  len = 0, cap = 20)
	ps.pool.emitters = make([dynamic]Particle_Emitter, len = 0, cap = 50)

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
	delete(ps.pool.effects)
	for &emitter in ps.pool.emitters {
		delete(emitter.particles)	
	}
	delete(ps.pool.emitters)
	delete(ps.pool.gradients)
}

particle_system_update :: proc(ps : ^Particle_System, dt : f32) {	
	// Counting sort by texure to reduce draw call 
	count   : [Particle_Texture_Id]int
	offsets : [Particle_Texture_Id]int

	// Prepare the counting as update the particles
	for effect in ps.pool.effects {
		for &emitter in ps.pool.emitters[effect.emitters.offset:][:effect.emitters.length] {
			time_scale := emitter.config.time_scale.? or_else 1
			scaled_dt  := time_scale * dt
			#reverse for &p, i in emitter.particles {
				p.velocity  -= {0, emitter.config.gravity * scaled_dt, 0}
				p.position  += p.velocity * scaled_dt
				p.life_time -= scaled_dt
				if p.life_time < 0 {
					unordered_remove(&emitter.particles, i)
					continue
				}
				if emitter.config.size_ramp != nil {
					p.size = ease_sample(emitter.config.size_ramp, 1 - p.life_time / p.life_time_initial, p.size_initial)
				}
				count[p.texture] += 1
			}
		}	
	}

	total := 0
	for id in Particle_Texture_Id {
		offsets[id] += total
		total       += count[id]
	}

	ps.gpu_instancing.batching.offsets = offsets
	ps.gpu_instancing.batching.count   = count

	resize(&ps.gpu_instancing.instances, length = total)

	write_indices := offsets
	// Write instance data, have to loop through particle again
	for effect in ps.pool.effects {
		for &emitter in ps.pool.emitters[effect.emitters.offset:][:effect.emitters.length] {
			for &p, i in emitter.particles {
				ps.gpu_instancing.instances[write_indices[p.texture]] = Particle_Gpu_Instance {
					center       = p.position,
					color        = p.color,
					size         = p.size,
					stretch_size = p.stretch_size,
					velocity     = p.velocity,
					pivot_offset = emitter.config.pivot_offset,
				}
				write_indices[p.texture] += 1	
			}
		}
	}
}

particle_system_draw :: proc(ps : ^Particle_System, renderer : ^Renderer) {
	// Nothing to draw, on debug mode sg panics when draw with zero size buffer
	if len(ps.gpu_instancing.instances) == 0 do return

	// Upload the instance batched by texture to the GPU 
	
	sg.write_buffer_transient({
        dst = { buffer = ps.bindings.vertex_buffers[1] },
        src = { data =
        	{
        		ptr  = raw_data(&ps.gpu_instancing.instances),
        		size = cast(uint)slice.size(ps.gpu_instancing.instances[:])
        	}
        },
    })

	for offset, id in ps.gpu_instancing.batching.offsets {
		ps.bindings.views[0] = renderer_get_texture_view(renderer, particle_texture_ids[id])
		ps.bindings.vertex_buffer_offsets[1] = cast(i32)(offset * size_of(Particle_Gpu_Instance))
		renderer_draw_bindings(
	    	renderer       = renderer,
	    	bindings       = ps.bindings,
	    	index_count    = 6,
	    	pipeline       = .Particle_Alpha_Blend,
	    	instance_count = ps.gpu_instancing.batching.count[id],
	    )
	    // for i in 0..<ps.gpu_instancing.batching.count[id] {
		//     debug_draw_push_wire_box(
		//     	draw      = debug_draw_current(),
		//     	half_size = .1,
		//     	color     = hsv(120),
		//     	position  = ps.gpu_instancing.instances[offset + i].center,
		//     )
	    // }
	}
}
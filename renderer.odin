package main

import "core:slice"
import "core:math/linalg"
import sg "thirdparty/sokol-odin/sokol/gfx"
import shaders "shaders"
import "core:image/png"

Pipeline_Vars :: struct {
	grid_size : f32, // used for Unlit_Grid_Triangles
}

Pipeline_Type :: enum u8 {
	Unlit_Triangles,
	Unlit_Lines,
	Unlit_Triangles_Overlay,
	Unlit_Grid_Triangles,
	Skinned_Unlit_Triangles,
	Skinned_Unlit_Lines,
	Unlit_Lines_Overlay,
	Particle_Alpha_Blend,
}

Pipeline_Resource :: struct {
	pipeline : sg.Pipeline,
	shader   : sg.Shader,
}

Texture_Id :: enum u8 {
    Bullet,
    Bullet_01,
    Circle_01,
    Glow,
    Spike,
}

@(rodata)
texture_files : [Texture_Id][]byte = {
    .Bullet    = #load("assets/textures/bullet.png"),
    .Bullet_01 = #load("assets/textures/bullet_01.png"),
    .Circle_01 = #load("assets/textures/circle_01.png"),
    .Glow      = #load("assets/textures/glow.png"),
    .Spike     = #load("assets/textures/spike.png"),
}

Renderer :: struct {
	texture_images : [Texture_Id]sg.Image,
	texture_views  : [Texture_Id]sg.View,
	pip_resources  : [Pipeline_Type]Pipeline_Resource,
	shaders        : [Pipeline_Type]sg.Shader,
	bindings       : sg.Bindings,
	viewport       : ^Viewport,
	camera         : ^Camera,
}

// For .RGBA8 pixel format
@(rodata)
white_pixel : []u32 = { 0xFFFFFFFF }
// This would be managed by the renderer, so its usage must be bound to
// renderer life time, can be used as a temporal sample image
sg_placeholder_image : sg.Image

renderer_init :: proc(renderer : ^Renderer, allocator := context.allocator) {
	// This is somewhat a shared resource for other graphical module to use
	sg_placeholder_image = sg.make_image({
		width = 1,
		height = 1,
		data = {
			mip_levels = {
				0 = {
					ptr = raw_data(white_pixel),
					size = cast(uint)slice.size(white_pixel)
				}
			}
		}
	})

	unlit_shader         := sg.make_shader(shaders.unlit_shader_desc(sg.query_backend()))
	unlit_grid_shader    := sg.make_shader(shaders.unlit_grid_shader_desc(sg.query_backend()))
	unlit_skinned_shader := sg.make_shader(shaders.skinned_shader_desc(sg.query_backend()))
	particle_ab_shader   := sg.make_shader(shaders.particle_ab_shader_desc(sg.query_backend()))
	
	for pipeline_type in Pipeline_Type {
		pip_res := &renderer.pip_resources[pipeline_type]
		
		switch pipeline_type {
		case .Unlit_Triangles:
			pip_res.shader   = unlit_shader
			pip_res.pipeline = sg.make_pipeline({
				index_type  = .UINT16,
				shader      = pip_res.shader,
				layout      = {
					attrs   = {
						shaders.ATTR_unlit_pos       = { format = .FLOAT3 },
						shaders.ATTR_unlit_color0    = { format = .FLOAT4 },
						shaders.ATTR_unlit_texcoord0 = { format = .FLOAT2 },
					}
				},
				cull_mode   = .BACK,
				depth       = {
					pixel_format  = .DEPTH,
					write_enabled = true,
					compare       = .LESS_EQUAL
				},
				colors      = {
					0 = {
						pixel_format = .RGBA8,
					}
				},
				primitive_type = .TRIANGLES,
			})
		case .Unlit_Grid_Triangles:
			pip_res.shader   = unlit_grid_shader
			pip_res.pipeline = sg.make_pipeline({
				index_type  = .UINT16,
				shader      = pip_res.shader,
				layout      = {
					attrs   = {
						shaders.ATTR_unlit_pos       = { format = .FLOAT3 },
						shaders.ATTR_unlit_color0    = { format = .FLOAT4 },
						shaders.ATTR_unlit_texcoord0 = { format = .FLOAT2 },
					}
				},
				cull_mode   = .BACK,
				depth       = {
					pixel_format  = .DEPTH,
					write_enabled = true,
					compare       = .LESS_EQUAL
				},
				colors      = {
					0 = {
						pixel_format = .RGBA8,
					}
				},
				primitive_type = .TRIANGLES,
			})
		case .Unlit_Lines:
			pip_res.shader   = unlit_shader 
			pip_res.pipeline = sg.make_pipeline({
				index_type  = .UINT16,
				shader      = pip_res.shader,
				layout      = {
					attrs   = {
						shaders.ATTR_unlit_pos       = { format = .FLOAT3 },
						shaders.ATTR_unlit_color0    = { format = .FLOAT4 },
						shaders.ATTR_unlit_texcoord0 = { format = .FLOAT2 },
					}
				},
				cull_mode   = .NONE,
				depth       = {
					write_enabled = false,
					compare       = .LESS_EQUAL
				},
				colors      = {
					0 = {
						pixel_format = .RGBA8,
					}
				},
				primitive_type = .LINES,
			})
		case .Unlit_Triangles_Overlay:
			pip_res.shader   = unlit_shader
			pip_res.pipeline = sg.make_pipeline({
				index_type  = .UINT16,
				shader      = pip_res.shader,
				layout      = {
					attrs   = {
						shaders.ATTR_unlit_pos       = { format = .FLOAT3 },
						shaders.ATTR_unlit_color0    = { format = .FLOAT4 },
						shaders.ATTR_unlit_texcoord0 = { format = .FLOAT2 },
					}
				},
				cull_mode   = .BACK,
				depth       = {
					pixel_format  = .DEPTH,
					write_enabled = false,
					compare       = .ALWAYS,
				},
				colors      = {
					0 = {
						pixel_format = .RGBA8,
					}
				},
				primitive_type = .TRIANGLES,
			})
		case .Unlit_Lines_Overlay:
			pip_res.shader   = unlit_shader 
			pip_res.pipeline = sg.make_pipeline({
				index_type  = .UINT16,
				shader      = pip_res.shader,
				layout      = {
					attrs   = {
						shaders.ATTR_unlit_pos       = { format = .FLOAT3 },
						shaders.ATTR_unlit_color0    = { format = .FLOAT4 },
						shaders.ATTR_unlit_texcoord0 = { format = .FLOAT2 },
					}
				},
				cull_mode   = .NONE,
				depth       = {
					write_enabled = false,
					compare       = .ALWAYS
				},
				colors      = {
					0 = {
						pixel_format = .RGBA8,
					}
				},
				primitive_type = .LINES,
			})
		case .Skinned_Unlit_Triangles:
			pip_res.shader   = unlit_skinned_shader
			pip_res.pipeline = sg.make_pipeline({
				index_type  = .UINT16,
				shader      = pip_res.shader,
				layout      = {
					attrs   = {
						shaders.ATTR_skinned_pos       = { format = .FLOAT3 },
						shaders.ATTR_skinned_color0    = { format = .FLOAT4 },
						shaders.ATTR_skinned_texcoord0 = { format = .FLOAT2 },
						shaders.ATTR_skinned_joints    = { format = .FLOAT4 },
						shaders.ATTR_skinned_weights   = { format = .FLOAT4 },
					}
				},
				cull_mode    = .BACK,
				depth        = {
					pixel_format  = .DEPTH,
					write_enabled = true,
					compare       = .LESS_EQUAL
				},
				face_winding = .CCW, 
				colors       = {
					0 = {
						pixel_format = .RGBA8,
					}
				},
				primitive_type = .TRIANGLES,
			})
		case .Skinned_Unlit_Lines:
			pip_res.shader   = unlit_skinned_shader
			pip_res.pipeline = sg.make_pipeline({
				index_type  = .UINT16,
				shader      = pip_res.shader,
				layout      = {
					attrs   = {
						shaders.ATTR_skinned_pos       = { format = .FLOAT3 },
						shaders.ATTR_skinned_color0    = { format = .FLOAT4 },
						shaders.ATTR_skinned_texcoord0 = { format = .FLOAT2 },
						shaders.ATTR_skinned_joints    = { format = .FLOAT4 },
						shaders.ATTR_skinned_weights   = { format = .FLOAT4 },
					}
				},
				cull_mode    = .NONE,
				face_winding = .CCW, 
				depth        = {
					write_enabled = false,
					compare       = .LESS_EQUAL,
				},
				colors      = {
					0 = {
						pixel_format = .RGBA8,
					}
				},
				primitive_type = .LINES,
			})
		case .Particle_Alpha_Blend:
			pip_res.shader   = particle_ab_shader
			pip_res.pipeline = sg.make_pipeline({
				index_type  = .UINT16,
				shader      = pip_res.shader,
				layout      = {
					buffers = {
						// vertex buffer
						0 = {
							stride    = 0, // will be computed
							step_func = .PER_VERTEX, 
							step_rate = 1,
						},
						// instance buffer
						1 = {
							stride    = 0, // will be computed
							step_func = .PER_INSTANCE, 
							step_rate = 1,
						},
					},
					attrs   = {
						// in vertex buffer
						shaders.ATTR_particle_ab_corner       = { format = .FLOAT2, buffer_index = 0},
						// in instance buffer
						shaders.ATTR_particle_ab_color        = { format = .FLOAT4, buffer_index = 1},
						shaders.ATTR_particle_ab_center       = { format = .FLOAT3, buffer_index = 1},
						shaders.ATTR_particle_ab_velocity     = { format = .FLOAT3, buffer_index = 1},
						shaders.ATTR_particle_ab_size         = { format = .FLOAT , buffer_index = 1},
						shaders.ATTR_particle_ab_stretch_size = { format = .FLOAT , buffer_index = 1},
						shaders.ATTR_particle_ab_pivot_offset = { format = .FLOAT2, buffer_index = 1},
					}
				},
				cull_mode   = .NONE,
				depth       = {
					pixel_format  = .DEPTH,
					write_enabled = false,
					compare       = .LESS_EQUAL
				},
				colors      = {
		            0 = {
		                pixel_format = .RGBA8, // must specify since Windows and stuff
		                blend = {
		                    enabled = true,
		                    src_factor_rgb   = .SRC_ALPHA,
		                    dst_factor_rgb   = .ONE_MINUS_SRC_ALPHA,
		                    src_factor_alpha = .ONE,
		                    dst_factor_alpha = .ONE_MINUS_SRC_ALPHA,
		                }
		            }
		        },
				primitive_type = .TRIANGLES,
			})
		}
	}

    // Load textures
    for _, texture in renderer.texture_images {
        img, err := png.load(texture_files[texture], {.alpha_add_if_missing}, allocator = allocator)
        assert(err == nil)
        defer png.destroy(img)

        renderer.texture_images[texture] = sg.make_image({
            width  = cast(i32)img.width,
            height = cast(i32)img.height,
            data   = {
                mip_levels = {
                    0 = {
                        ptr  = raw_data(img.pixels[:]),
                        size = cast(uint)slice.size(img.pixels[:]),
                    }
                }
            }
        })
        renderer.texture_views[texture] = sg.make_view({
            texture = {
                image = renderer.texture_images[texture]
            }
        }) 
    }

}

renderer_begin :: proc(renderer : ^Renderer, camera : ^Camera, viewport : ^Viewport) {
	renderer.camera = camera
	renderer.viewport = viewport
}

renderer_end :: proc(renderer : ^Renderer) {
	// nothing for now
}

renderer_destroy :: proc(renderer : ^Renderer) {
	for p in renderer.pip_resources {
		sg.destroy_shader(p.shader)
		sg.destroy_pipeline(p.pipeline)
	}

	// destroy shared resources, seems like the right place
	sg.destroy_image(sg_placeholder_image)
	for img in renderer.texture_images {
		sg.destroy_image(img)
	}
	for view in renderer.texture_views {
		sg.destroy_view(view)
	}
}

renderer_draw_mesh :: proc(
	renderer     : ^Renderer,
	mesh         : ^Mesh,
	position     : [3]f32,
	rotation     : quaternion128,
) {
	camera   := renderer.camera
	viewport := renderer.viewport

	sg.apply_pipeline(renderer.pip_resources[.Unlit_Triangles].pipeline)
	
	model_matrix := linalg.matrix4_translate(position) * linalg.matrix4_from_quaternion(rotation)

	params : shaders.Unlit_Vs_Params = {
		mvp = camera_view_projection_matrix(camera, viewport) * model_matrix,
	}
	
	// Warning: This assumes alot, that all pipelines must use mvp and the ub index is 0
	sg.apply_uniforms(0, {ptr = &params, size = size_of(params)})
	sg.apply_bindings(mesh.bindings)

	sg.draw(0, mesh.index_count, 1)
}

renderer_draw_model :: proc {
	renderer_draw_model_by_matrix,
	renderer_draw_model_by_transform,
}

renderer_draw_model_by_matrix :: proc(
	renderer     : ^Renderer,
	model        : Model,
	model_matrix : matrix[4, 4]f32,
	wireframe    : bool   = false,
	tint         : [4]f32 = 1,
) {
	pipeline : Pipeline_Type = wireframe ? .Skinned_Unlit_Lines : .Skinned_Unlit_Triangles 

	sg.apply_pipeline(renderer.pip_resources[pipeline].pipeline)
	
	params : shaders.Skinned_Vs_Params = {
		mvp  = camera_view_projection_matrix(renderer.camera, renderer.viewport) * model_matrix,
		tint = tint, 
	}

	assert(len(model.model_to_bone_matrix) <= len(params.bones))
	for _, i in model.bones {
		params.bones[i] = model.bones[i].model_matrix * model.model_to_bone_matrix[i]
	}
	
	// Warning: This assumes alot, that all pipelines must use mvp and the ub index is 0
	sg.apply_uniforms(0, {ptr = &params, size = size_of(params)})
	bindings    := model.bindings
	bindings.index_buffer = wireframe ? model.wireframe_index_buffer : model.index_buffer
	index_count := wireframe ? model.wireframe_index_count : model.index_count
	sg.apply_bindings(bindings)

	sg.draw(0, index_count, 1)
}

renderer_draw_model_by_transform :: proc(
	renderer  : ^Renderer,
	model     : Model,
	position  : [3]f32,
	rotation  : quaternion128,
	wireframe : bool   = false,
	tint      : [4]f32 = 1,
) {
	model_matrix := linalg.matrix4_translate(position) * linalg.matrix4_from_quaternion(rotation)
	renderer_draw_model_by_matrix(renderer, model, model_matrix, wireframe = wireframe, tint = tint)
}

renderer_calculate_mvp :: proc(renderer : ^Renderer) -> matrix[4,4]f32 {
	return camera_view_projection_matrix(renderer.camera, renderer.viewport)
}

renderer_get_texture_view :: proc(renderer : ^Renderer, texture : Texture_Id) -> sg.View {
	return renderer.texture_views[texture]
}

renderer_draw_bindings :: proc(
	renderer       : ^Renderer,
	bindings       : sg.Bindings,
	index_count    : int, 
	pipeline       : Pipeline_Type,
	instance_count : int = 1,
	draw_offset    : int = 0,
	pip_vars       : Pipeline_Vars = {},
) {
	sg.apply_pipeline(renderer.pip_resources[pipeline].pipeline)
	// TODO: calculate once
	mvp : matrix[4,4]f32 = renderer_calculate_mvp(renderer)
	#partial switch pipeline {
	case .Unlit_Grid_Triangles:
		params : shaders.Unlit_Grid_Vs_Params = {
			mvp       = mvp,
			grid_size = pip_vars.grid_size
		}
		sg.apply_uniforms(0, {ptr = &params, size = size_of(params)})
	case .Particle_Alpha_Blend:
		// TODO: calculate once
		cam_right, cam_up, cam_forward := camera_basis(renderer.camera, renderer.viewport)
		params : shaders.Particle_Ab_Vs_Params = {
			mvp         = mvp,
			cam_right   = cam_right,
			cam_up      = cam_up,
			cam_forward = cam_forward,
		}
		sg.apply_uniforms(0, {ptr = &params, size = size_of(params)})
	case:
		params : shaders.Unlit_Vs_Params = {
			mvp = mvp,
		}
		sg.apply_uniforms(0, {ptr = &params, size = size_of(params)})
	}

	sg.apply_bindings(bindings)
	sg.draw(draw_offset, index_count, instance_count)
}

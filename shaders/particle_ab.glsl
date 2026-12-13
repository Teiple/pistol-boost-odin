@header package shaders
@header import sg "../thirdparty/sokol-odin/sokol/gfx"
@ctype mat4 matrix[4,4]f32

@vs vs
layout(binding=0) uniform particle_ab_vs_params {
    mat4 mvp;
    vec3 cam_right;
    vec3 cam_up;
};

// goes into vertex buffer
in vec2  corner;

// goes into instance buffer
in vec4  color;
in vec3  center;
in float size;

out vec4 v_color;
out vec2 v_uv;

void main() {
    // corner range -.5 -> .5
    vec3 world  = center + cam_right * (corner.x * size) + cam_up * (corner.y * size);
    gl_Position = mvp * vec4(world, 1);
    
    v_color = color;
    v_uv    = corner + .5; // move range to 0 -> 1
}
@end

@fs fs
layout(binding=0) uniform texture2D particle_ab_tex;
layout(binding=0) uniform sampler particle_ab_smp;

in vec4 v_color;
in vec2 v_uv;
out vec4 frag_color;

void main() {
    frag_color = texture(sampler2D(particle_ab_tex, particle_ab_smp), v_uv) * v_color;
}
@end

in vec2  uv;
@program particle_ab vs fs
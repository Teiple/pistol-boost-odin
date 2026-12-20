@header package shaders
@header import sg "../thirdparty/sokol-odin/sokol/gfx"
@ctype mat4 matrix[4,4]f32

@vs vs
layout(binding=0) uniform particle_ab_vs_params {
    mat4 mvp;
    vec3 cam_right;
    vec3 cam_up;
    vec3 cam_forward;
};

// goes into vertex buffer
in vec2  corner;

// goes into instance buffer
in vec4  color;
in vec3  center;
in vec3  velocity;
in float size;
in float stretch_size;
in vec2  pivot_offset;

out vec4 v_color;
out vec2 v_uv;

void main() {
    vec3  axis_x = vec3(0);
    vec3  axis_y = vec3(0);
    float size_y = size;

    if (stretch_size != 0) {
        axis_y = dot(velocity, velocity) > 1e-8 ? normalize(velocity) : cam_up;
        axis_x = cross(-cam_forward, axis_y);
        // safe normalization
        axis_x = dot(axis_x, axis_x)     > 1e-8 ? normalize(axis_x) : cam_right;
        size_y = size * stretch_size;
    } else {
        axis_x = cam_right;
        axis_y = cam_up;
        size_y = size;
    }

    // corner range -.5 -> .5
    vec3 world  = center + axis_x * size * (corner.x + pivot_offset.x) + axis_y * size_y * (corner.y + pivot_offset.y);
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
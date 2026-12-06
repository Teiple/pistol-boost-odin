@header package shaders
@header import sg "../thirdparty/sokol-odin/sokol/gfx"
@ctype mat4 matrix[4,4]f32

@vs vs
layout(binding=0) uniform unlit_grid_vs_params {
    mat4  mvp;
    float grid_size;
};

in vec4 pos;
in vec4 color0;
in vec2 texcoord0;

out vec4  color;
out vec2  uv;
out vec4  passed_pos;
out float passed_grid_size;

void main() {
    gl_Position = mvp * pos;
    color = color0;
    uv = texcoord0;
    passed_pos = pos;
    passed_grid_size = grid_size;
}
@end

@fs fs
layout(binding=0) uniform texture2D unlit_grid_tex;
layout(binding=0) uniform sampler   unlit_grid_smp;

in vec4 color;
in vec2 uv;

in vec4  passed_pos;
in float passed_grid_size;

out vec4 frag_color;

// I still don't understand this
float grid(vec3 p, float size) {
    vec3 q = abs(fract(p / size + 0.5) - 0.5) / fwidth(p / size);
    float factor = min(min(q.x, q.y), q.z);
    return 1.0 - smoothstep(0.0, 1.0, factor);
}

void main() {
    frag_color = texture(sampler2D(unlit_grid_tex, unlit_grid_smp), uv) * color;
    frag_color.rgb = mix(frag_color.rgb, vec3(.2), .5 * grid(passed_pos.xyz, passed_grid_size));
}
@end

@program unlit_grid vs fs
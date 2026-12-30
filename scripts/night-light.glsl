#version 300 es
precision highp float;

uniform sampler2D tex;
in vec2 v_texcoord;
out vec4 fragColor;

void main() {
    vec4 color = texture(tex, v_texcoord);
    color.r *= 1.0;
    color.g *= 0.88;
    color.b *= 0.68;
    fragColor = color;
}

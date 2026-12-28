#version 440
// Fades the edges of a scrolling view where more content follows.
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float reach;
    // Which edges fade, and where the fade starts and ends.
    vec2 ends;
    vec2 ramp;
};
layout(binding=1) uniform sampler2D source;
void main(){
    vec2 a=mix(vec2(1.),clamp(vec2(qt_TexCoord0.y,1.-qt_TexCoord0.y)/reach,0.,1.),ends);
    fragColor=texture(source,qt_TexCoord0)*smoothstep(ramp.x,ramp.y,min(a.x,a.y))*qt_Opacity;
}

#version 440
// A new cover grows out of dots until they meet. Its own colours stay as they are.
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float pitch;
    vec2 resolution;
    float progress;
};
layout(binding=1) uniform sampler2D source;
float b2(vec2 p){vec2 b=mod(floor(p),2.);return 2.*abs(b.x-b.y)+b.y;}
float b8(vec2 p){return (16.*b2(p)+4.*b2(floor(p*.5))+b2(floor(p*.25))+.5)/64.;}
void main(){
    vec2 px=floor(qt_TexCoord0*resolution)+.5;
    vec2 cell=floor(px/pitch),c=(cell+.5)*pitch;
    float turn=.55*(c.x+c.y)/(resolution.x+resolution.y)+.30*b8(cell);
    float r=.80*smoothstep(0.,1.,clamp((progress*1.85-turn),0.,1.)),aa=.62/pitch;
    float on=progress>=1.?1.:(1.-smoothstep(r-aa,r+aa,length(px-c)/pitch))*step(.01,r);
    fragColor=texture(source,qt_TexCoord0)*on*qt_Opacity;
}

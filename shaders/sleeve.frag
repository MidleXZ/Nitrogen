#version 440
// A picture with round corners, cropped to its frame. Below full progress it grows out of dots until they meet.
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float radius;
    vec2 resolution;
    vec2 crop;
    float pitch;
    float progress;
};
layout(binding=1) uniform sampler2D source;
float b2(vec2 p){vec2 b=mod(floor(p),2.);return 2.*abs(b.x-b.y)+b.y;}
float b8(vec2 p){return (16.*b2(p)+4.*b2(floor(p*.5))+b2(floor(p*.25))+.5)/64.;}
void main(){
    vec4 c=texture(source,(qt_TexCoord0-.5)*crop+.5);
    if(progress<1.){
        vec2 px=floor(qt_TexCoord0*resolution)+.5;
        vec2 cell=floor(px/pitch),m=(cell+.5)*pitch;
        float turn=.55*(m.x+m.y)/(resolution.x+resolution.y)+.30*b8(cell);
        float r=.80*smoothstep(0.,1.,clamp((progress*1.85-turn),0.,1.)),aa=.62/pitch;
        c*=(1.-smoothstep(r-aa,r+aa,length(px-m)/pitch))*step(.01,r);
    }
    vec2 q=abs(qt_TexCoord0-.5)*resolution-.5*resolution+radius;
    float edge=length(max(q,vec2(0.)))+min(max(q.x,q.y),0.)-radius;
    fragColor=c*smoothstep(0.,1.,clamp(.5-edge,0.,1.))*qt_Opacity;
}

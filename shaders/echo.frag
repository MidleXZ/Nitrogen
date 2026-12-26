#version 440
// Cover art seen through the window's dot lattice. Dot size follows its light.
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float pitch;
    vec2 resolution;
    vec2 origin;
    vec2 centre;
    float span;
    float phase;
    vec4 deep;
    vec4 blue;
    vec4 mint;
    float blend;
    float sound;
    float light;
    float tall;
    int shape;
};
layout(binding=1) uniform sampler2D before;
layout(binding=2) uniform sampler2D after;
float b2(vec2 p){vec2 b=mod(floor(p),2.);return 2.*abs(b.x-b.y)+b.y;}
float b8(vec2 p){return (16.*b2(p)+4.*b2(floor(p*.5))+b2(floor(p*.25))+.5)/64.;}
float art(vec2 p){
    return dot(mix(texture(before,p).rgb,texture(after,p).rgb,blend),vec3(.30,.59,.11));
}
void main(){
    vec2 px=floor(qt_TexCoord0*resolution)+.5;
    vec2 cell=floor((px+origin)/pitch);
    vec2 c=(cell+.5)*pitch-origin;
    vec2 q=c/resolution;
    vec2 s=(c-centre)/span+.5;
    s=1.-abs(mod(s,2.)-1.);
    float mean=0.;
    for(int i=0;i<3;i++)for(int j=0;j<3;j++)mean+=art(vec2(.18+.32*float(i),.18+.32*float(j)));
    mean/=9.;
    float v=art(s);
    float form=clamp(.44+(v-mean)*1.55,.04,1.);
    float drift=.5+.5*sin(q.x*4.6+q.y*2.7-phase*.30+2.2*sin(q.y*3.1+phase*.17));
    float mask;
    if(shape==0){
        float left=smoothstep(.02,.62,q.x+.10*sin(q.y*5.+phase*.12));
        // Light withdraws to the right as it falls, so rows below stay clear.
        float low=1.-smoothstep(.40,1.,q.y+.34*(1.-q.x)+.04*sin(q.x*6.-phase*.14));
        mask=left*mix(low,.35+.65*(1.-smoothstep(.25,1.,q.y)),tall);
    }else if(shape==2){
        mask=1.;
        drift=.72;
    }else mask=0.;
    mask*=mix(.30,1.,smoothstep(0.,150.*pitch/6.,c.y+origin.y));
    float k=clamp(form*(.56+.60*drift)*mask*(1.+.45*sound),0.,1.);
    float tone=clamp(k+(b8(cell)-.5)*.30*smoothstep(.01,.10,k),0.,1.);
    float r=.48*sqrt(tone),aa=.62/pitch;
    float dotted=(1.-smoothstep(r-aa,r+aa,length(px-c)/pitch))*smoothstep(.02,.08,tone);
    float hue=clamp(form*.95+.42*(drift-.5),0.,1.);
    vec3 col=hue<.5?mix(deep.rgb,blue.rgb,hue*2.):mix(blue.rgb,mint.rgb,hue*2.-1.);
    float a=dotted*(.30+.70*tone)*light;
    a=max(a,k*.10*light);
    fragColor=vec4(col*a,a)*qt_Opacity;
}

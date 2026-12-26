#version 440
// An outlined icon redrawn in lit dots, with a slow band of light passing through it.
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float pitch;
    vec2 resolution;
    float phase;
    float inset;
    vec4 deep;
    vec4 blue;
    vec4 mint;
};
layout(binding=1) uniform sampler2D source;
float ink(vec2 p){
    p=(p-inset)/(1.-2.*inset);
    if(p.x<0.||p.y<0.||p.x>1.||p.y>1.)return 0.;
    return texture(source,p).a;
}
void main(){
    vec2 px=floor(qt_TexCoord0*resolution)+.5;
    vec2 shift=floor(mod(resolution,pitch)*.5);
    vec2 cell=floor((px-shift)/pitch);
    vec2 c=(cell+.5)*pitch+shift;
    vec2 p=c/resolution;
    vec2 e=vec2(.30,0.)*pitch/resolution;
    float on=ink(p)*.4+.15*(ink(p+e)+ink(p-e)+ink(p+e.yx)+ink(p-e.yx));
    float r=length(p-.5)*2.;
    float halo=pow(max(0.,1.-r),1.35);
    float band=pow(.5+.5*sin((p.x+p.y)*4.2-phase*.9),4.);
    float power=max(halo*(.16+.20*band),smoothstep(.16,.62,on)*(.70+.30*band));
    float size=.47*sqrt(power),aa=.62/pitch;
    float dotted=(1.-smoothstep(size-aa,size+aa,length(px-c)/pitch))*smoothstep(.01,.05,power);
    float hue=clamp(smoothstep(.16,.62,on)*(.55+.45*band)+.25*(1.-p.y),0.,1.);
    vec3 col=hue<.5?mix(deep.rgb,blue.rgb,hue*2.):mix(blue.rgb,mint.rgb,hue*2.-1.);
    float a=dotted*(.35+.65*power);
    fragColor=vec4(col*a,a)*qt_Opacity;
}

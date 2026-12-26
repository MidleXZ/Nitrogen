#version 440
// Thirty-two smooth bars and falling peaks, mirrored from the play button outward.
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float bars;
    vec2 resolution;
    mat4 low;
    mat4 high;
    mat4 lowPeak;
    mat4 highPeak;
    vec4 blue;
    vec4 mint;
    vec4 jade;
    float unit;
    float flip;
};
float level(int i){return i<16?low[i-4*(i/4)][i/4]:high[(i-16)-4*((i-16)/4)][(i-16)/4];}
float peak(int i){return i<16?lowPeak[i-4*(i/4)][i/4]:highPeak[(i-16)-4*((i-16)/4)][(i-16)/4];}
float pill(vec2 p,vec2 half_,float r){
    vec2 q=abs(p)-half_+r;
    return length(max(q,vec2(0.)))+min(max(q.x,q.y),0.)-r;
}
void main(){
    vec2 px=qt_TexCoord0*resolution;
    float x=flip>.5?resolution.x-px.x:px.x;
    float step_=max(3.,floor(resolution.x/bars));
    float n=clamp(floor(x/step_),0.,bars-1.);
    int i=int(floor(n*31./max(1.,bars-1.)+.5));
    float w=.5*max(2.,floor(step_*.58));
    float mid=n*step_+w;
    float full=resolution.y-4.*unit;
    float h=max(w,level(i)*full*.5);
    float bar=pill(vec2(x-mid,px.y-(resolution.y-h)),vec2(w,h),w);
    float cap=pill(vec2(x-mid,px.y-(resolution.y-max(2.*h,peak(i)*full)-2.5*unit)),vec2(w,.85*unit),.85*unit);
    float a=1.-smoothstep(-.5,.5,bar);
    float lift=smoothstep(.02,.10,peak(i)-level(i));
    a=max(a,(1.-smoothstep(-.5,.5,cap))*lift*.85);
    float t=n/max(1.,bars-1.);
    vec3 c=t<.55?mix(blue.rgb,mint.rgb,t/.55):mix(mint.rgb,jade.rgb,(t-.55)/.45);
    a*=(1.-.45*smoothstep(.6,1.,t))*step(x,bars*step_);
    fragColor=vec4(c*a,a)*qt_Opacity;
}

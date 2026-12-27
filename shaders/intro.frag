#version 440
// The wordmark flies together out of scattered dots. Every group of dots has its own path home.
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float pitch;
    vec2 resolution;
    vec4 home;
    vec4 blue;
    vec4 mint;
    vec4 jade;
    vec4 ink;
    float time;
    float glint;
};
layout(binding=1) uniform sampler2D source;
const int GROUPS=26;
float hash(vec2 p){
    vec3 q=fract(vec3(p.xyx)*.1031);
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
void main(){
    vec2 px=floor(qt_TexCoord0*resolution)+.5;
    vec2 mid=home.xy+home.zw*.5;
    vec3 col=vec3(0.);
    float a=0.;
    for(int i=0;i<GROUPS;i++){
        vec2 id=vec2(float(i)+1.,7.);
        float t=clamp((time-.34*hash(id))/.66,0.,1.);
        float u=pow(1.-t,3.);
        float turn=(hash(id+1.)-.5)*3.4*u,zoom=1.+u*(1.5+6.*hash(id+2.));
        vec2 away=(vec2(hash(id+3.),hash(id+4.))-.5)*resolution*1.15*u;
        vec2 q=px-mid-away;
        q=mat2(cos(turn),-sin(turn),sin(turn),cos(turn))*q/zoom+mid-home.xy;
        if(q.x<0.||q.y<0.||q.x>=home.z||q.y>=home.w)continue;
        vec2 cell=floor(q/pitch);
        if(int(hash(cell)*float(GROUPS))!=i)continue;
        vec2 c=(cell+.5)*pitch,p=c/home.zw,e=vec2(.25*pitch)/home.zw;
        float lit=.25*(texture(source,p+e).a+texture(source,p-e).a+texture(source,p+vec2(e.x,-e.y)).a+texture(source,p+vec2(-e.x,e.y)).a);
        if(lit<.10)continue;
        float r=.48*sqrt(lit),aa=min(.30,.62/pitch);
        float on=(1.-smoothstep(r-aa,r+aa,length(q-c)*zoom/pitch))*smoothstep(0.,.22,t);
        if(on<=a)continue;
        a=on;
        col=p.x<.55?mix(blue.rgb,mint.rgb,p.x/.55):mix(mint.rgb,jade.rgb,(p.x-.55)/.45);
        col=mix(col,ink.rgb,.8*exp(-pow((p.x+.18*p.y-glint)/.06,2.)));
    }
    fragColor=vec4(col*a,a)*qt_Opacity;
}

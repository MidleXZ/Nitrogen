#version 440
// Mode 1 is snow and mode 2 is fireworks. Both light the dots of the window's lattice.
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float pitch;
    vec2 resolution;
    float phase;
    vec4 blue;
    vec4 mint;
    vec4 ink;
    int mode;
};
float hash(vec2 p){
    vec3 q=fract(vec3(p.xyx)*.1031);
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
void main(){
    vec2 px=floor(qt_TexCoord0*resolution)+.5;
    vec2 cell=floor(px/pitch),c=(cell+.5)*pitch,grid=resolution/pitch;
    float k=0.,hue=0.;
    if(mode==1){
        for(int i=0;i<3;i++){
            float f=float(i),wide=9.-f*2.,tall=26.-f*4.,fall=phase*(5.5-f*1.4);
            // Each tile of the falling sheet holds one flake that sways inside it.
            vec2 g=vec2(cell.x+.5,cell.y+.5-fall);
            float lane=floor(g.x/wide);
            g.y+=hash(vec2(lane,f+9.))*tall;
            vec2 id=vec2(lane,floor(g.y/tall)+f*37.);
            vec2 at=vec2((lane+.5+.26*sin(phase*(.5+.3*hash(id))+hash(id+3.)*6.28))*wide,(floor(g.y/tall)+.2+.6*hash(id+5.))*tall);
            float near=max(0.,1.-length(g-at)/(1.45-f*.25));
            k=max(k,near*step(.30,hash(id+7.))*(.80-f*.22));
        }
        hue=.6;
    }else{
        for(int i=0;i<4;i++){
            float f=float(i),beat=phase/3.4+f*.27;
            vec2 id=vec2(floor(beat),f+1.);
            float age=fract(beat)*1.5;
            if(age>1.||hash(id+11.)<.22)continue;
            vec2 from=vec2(.12+.76*hash(id),.14+.34*hash(id+2.))*grid;
            float size=grid.y*(.13+.13*hash(id+4.)),sparks=floor(18.+14.*hash(id+6.));
            vec2 d=cell+.5-from;
            d.y-=grid.y*.10*age*age;
            float r=length(d),a=atan(d.y,d.x)+hash(id+8.)*6.28;
            float ray=abs(fract(a/6.2832*sparks)-.5)*2.;
            float front=size*(1.-exp(-4.*age));
            float across=(1.-ray)*3.1416*max(r,1.)/sparks;
            float tail=smoothstep(front*.52,front,r)*step(r,front+.8);
            float spark=smoothstep(1.5,.2,across)*tail*pow(1.-age,1.2);
            float flash=exp(-r*r/14.)*exp(-age*16.);
            if(max(spark,flash)>k){k=max(spark,flash);hue=hash(id+10.);}
        }
    }
    float s=.46*sqrt(k),aa=.62/pitch;
    float a=(1.-smoothstep(s-aa,s+aa,length(px-c)/pitch))*smoothstep(.02,.08,k)*(.25+.65*k);
    vec3 col=hue<.45?mix(blue.rgb,mint.rgb,hue/.45):mix(mint.rgb,ink.rgb,min(1.,(hue-.45)/.3));
    fragColor=vec4(col*a,a)*qt_Opacity;
}

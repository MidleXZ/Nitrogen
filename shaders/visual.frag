#version 440
// Full-window views of the music: skyline, halo, tunnel, ridges and pulse.
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float pitch;
    vec2 resolution;
    mat4 low;
    mat4 high;
    float phase;
    float sound;
    float beat;
    vec4 deep;
    vec4 blue;
    vec4 mint;
    vec4 jade;
    int style;
};
float hash(vec2 p){
    vec3 q=fract(vec3(p.xyx)*.1031);
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float band(int i){i=clamp(i,0,31);return i<16?low[i-4*(i/4)][i/4]:high[(i-16)-4*((i-16)/4)][(i-16)/4];}
// Smooth level at x from 0 to 1.
float level(float x){float f=clamp(x,0.,1.)*31.,i=floor(f);f=fract(f);return mix(band(int(i)),band(int(i)+1),f*f*(3.-2.*f));}
void main(){
    vec2 px=floor(qt_TexCoord0*resolution)+.5;
    vec2 cell=floor(px/pitch),c=(cell+.5)*pitch;
    vec2 uv=c/resolution,p=(c-.5*resolution)/resolution.y;
    p.y=-p.y;
    float ax=.5*resolution.x/resolution.y,k=0.,hue=.3;
    if(style==0){
        // Skyline: bass in the middle, a reflection in the street below.
        float x=abs(p.x)/ax,col=floor(x*30.)/30.,h=level(col)*.62*(1.-.25*col)+.02;
        float y=p.y+.20,gap=smoothstep(.16,.26,abs(fract(x*30.)-.5)+.12);
        gap=step(abs(fract(x*30.)-.5),.38);
        if(y>0.)k=step(y,h)*gap*(.40+.60*y/h);
        else k=step(-y,h*.5)*gap*.34*(1.-(-y)/(h*.5))*(.6+.4*sin(y*90.+phase*2.));
        hue=clamp(y/.55,0.,1.);
        k+=.35*exp(-abs(y)*60.);
    }else if(style==1){
        // Halo: thirty-two rays around a breathing core.
        float r=length(p),a=abs(atan(p.x,p.y))/3.1416,ray=floor(a*48.)/48.;
        float R=.165+.022*beat,h=level(ray)*.27+.008;
        float spoke=step(abs(fract(a*48.)-.5),.36);
        k=step(R,r)*step(r,R+h)*spoke*(.45+.55*(r-R)/h);
        k+=.75*exp(-pow((r-R+.016)/.006,2.));
        k+=exp(-r*r/(.012+.012*beat))*(.35+.45*beat);
        hue=clamp((r-R)/.24,0.,1.);
    }else if(style==2){
        // Tunnel: rings of the spectrum that come out of the distance.
        vec2 q=p-vec2(.07*sin(phase*.31),.05*cos(phase*.23));
        float r=length(q)+.0001,a=abs(atan(q.x,q.y))/3.1416;
        float depth=.22/r+phase*.85,ring=floor(depth*2.),f=fract(depth*2.);
        float v=level(fract(a+hash(vec2(ring,1.))*.25)*.9);
        float panel=step(.12,fract(a*10.+ring*.5))*step(.22,f);
        k=panel*(.22+.95*v+.25*beat*step(.5,hash(vec2(ring,floor(a*10.)))))*smoothstep(.02,.24,r);
        hue=clamp(v*1.1+.15*sin(ring),0.,1.);
    }else if(style==3){
        // Ridges: one line per moment, stacked towards the viewer.
        for(int i=0;i<16;i++){
            float f=float(i)/15.,x=p.x/ax/(.62+.38*f);
            if(abs(x)>1.)continue;
            float env=pow(max(0.,cos(x*1.5708)),1.6);
            float amp=level(abs(x)*.9+.05*f)*(.35+.65*hash(vec2(float(i),3.)))+.10*sin(x*13.+phase*.9+float(i)*1.7)*sin(x*5.-phase*.5+float(i));
            float top=.27-.60*f+env*max(0.,amp)*.26;
            if(p.y<top){k=.14*env*(1.-f*.4)*exp(-(top-p.y)*20.);hue=.1;}
            float line=exp(-pow((p.y-top)*resolution.y/pitch/.85,2.));
            if(line>.12){k=line*(.45+.55*env);hue=clamp(amp*1.5,0.,1.);}
        }
    }else{
        // Pulse: beats push rings through a still field.
        float r=length(p),v=level(clamp(r/.95,0.,1.));
        float wave=.5+.5*cos(r*34.-phase*3.2);
        k=(.16+1.1*v)*mix(.25,1.,wave)*exp(-r*.7)+beat*exp(-pow((r-.12-.5*(1.-beat))/.045,2.))*.8;
        k+=.10*step(.985,hash(cell))*(.5+.5*sin(phase+hash(cell+2.)*6.28));
        hue=clamp(1.-r*1.25+.2*v,0.,1.);
    }
    k=clamp(k*(1.+.12*sound),0.,1.);
    float s=.47*sqrt(k),aa=.62/pitch;
    float a=(1.-smoothstep(s-aa,s+aa,length(px-c)/pitch))*smoothstep(.015,.06,k)*(.35+.65*k);
    vec3 col=hue<.4?mix(blue.rgb,mint.rgb,hue/.4*.8):mix(mix(blue.rgb,mint.rgb,.8),mix(mint.rgb,jade.rgb,.35),(hue-.4)/.6);
    col=mix(deep.rgb,col,smoothstep(0.,.35,k));
    fragColor=vec4(col*a,a)*qt_Opacity;
}

#version 440
// A turntable in dots. Grooves turn under a fixed light and the arm follows the song.
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float pitch;
    vec2 resolution;
    float turn;
    float progress;
    float arm;
    float sound;
    vec4 deep;
    vec4 blue;
    vec4 mint;
    vec4 ink;
    vec4 base;
};
const vec2 DISC=vec2(.455,.53),PIVOT=vec2(.935,.105);
const float RIM=.445;
float noise(float x){return fract(sin(x*91.7)*4375.5);}
float seg(vec2 p,vec2 a,vec2 b){vec2 q=p-a,d=b-a;return length(q-d*clamp(dot(q,d)/dot(d,d),0.,1.));}
void main(){
    vec2 px=floor(qt_TexCoord0*resolution)+.5;
    vec2 cell=floor(px/pitch),c=(cell+.5)*pitch,p=c/resolution,uv=px/resolution;
    vec2 v=p-DISC;
    float r=length(v),a=atan(v.y,v.x);
    float disc=1.-smoothstep(RIM-.006,RIM+.006,r);
    // Bands between songs, fine grooves, two shafts of light and a few pressed marks that show the turning.
    float band=smoothstep(.010,.020,abs(fract(r*9.)-.5)*.11);
    float groove=.5+.5*cos(r*resolution.x/pitch*2.1);
    float shine=pow(abs(cos(a+.62)),9.);
    float mark=smoothstep(.80,1.,cos((a-turn)*3.+noise(floor(r*24.))*6.28))*step(.35,noise(floor(r*24.)+3.));
    float edge=exp(-pow((r-RIM+.012)/.010,2.));
    float k=disc*(band*(.13+.09*groove+shine*(.52+.30*sound)+.16*mark)+.42*edge*(.35+.65*shine));
    vec3 col=mix(deep.rgb,blue.rgb,clamp(.25+shine*1.2+mark*.5,0.,1.));
    col=mix(col,mint.rgb,clamp(pow(shine,2.)*.85+edge*.25,0.,1.));
    // The arm swings from its rest to the outer groove, then inwards with the song.
    float tip=mix(.535,mix(.415,.205,progress),arm),reach=.60;
    vec2 to=DISC-PIVOT;
    float span=length(to),bend=acos(clamp((reach*reach+span*span-tip*tip)/(2.*reach*span),-1.,1.));
    float angle=atan(to.y,to.x)-bend;
    vec2 end=PIVOT+reach*vec2(cos(angle),sin(angle));
    float beam=1.-smoothstep(.008,.014,seg(p,PIVOT-.09*vec2(cos(angle),sin(angle)),end));
    float head=1.-smoothstep(.017,.024,seg(p,end-.050*vec2(cos(angle),sin(angle)),end));
    float hub=1.-smoothstep(.040,.048,length(p-PIVOT));
    float lit=max(max(beam*.72,head*.95),hub*.8);
    k=mix(k,lit,step(.05,lit));
    col=mix(col,mix(ink.rgb,mint.rgb,.35*head),step(.05,lit));
    float s=.47*sqrt(clamp(k,0.,1.)),aa=.62/pitch;
    float dotted=(1.-smoothstep(s-aa,s+aa,length(px-c)/pitch))*smoothstep(.02,.07,k)*(.40+.60*k);
    // A dark plate keeps the scene out of the grooves.
    float plate=(1.-smoothstep(RIM-.002,RIM+.002,length(uv-DISC)))*.80;
    fragColor=vec4(mix(base.rgb*plate,col,dotted),plate+dotted*(1.-plate))*qt_Opacity;
}

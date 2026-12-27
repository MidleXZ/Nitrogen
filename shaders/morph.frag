#version 440
// One icon breaks into dots that gather again as another. Both ends are the crisp icons.
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float pitch;
    vec2 resolution;
    float turn;
};
layout(binding=1) uniform sampler2D before;
layout(binding=2) uniform sampler2D after;
float b2(vec2 p){vec2 b=mod(floor(p),2.);return 2.*abs(b.x-b.y)+b.y;}
float b4(vec2 p){return (4.*b2(p)+b2(floor(p*.5))+.5)/16.;}
void main(){
    vec2 px=floor(qt_TexCoord0*resolution)+.5,cell=floor(px/pitch),c=(cell+.5)*pitch;
    float t=smoothstep(0.,1.,clamp(turn*1.7-.7*b4(cell),0.,1.));
    float bend=4.*turn*(1.-turn);
    // Dots swirl a little while they change places.
    vec2 q=c/resolution-.5;
    float angle=bend*.5*(turn<.5?1.:-1.);
    vec2 p=mat2(cos(angle),sin(angle),-sin(angle),cos(angle))*q+.5;
    float lit=mix(texture(before,p).a,texture(after,p).a,t);
    float r=.52*sqrt(lit),aa=.55/pitch;
    vec4 ink=vec4(.918,.957,1.,1.);
    float dotted=(1.-smoothstep(r-aa,r+aa,length(px-c)/pitch))*smoothstep(.08,.2,lit);
    vec4 solid=mix(texture(before,qt_TexCoord0),texture(after,qt_TexCoord0),step(.5,turn));
    fragColor=mix(solid,ink*dotted,smoothstep(0.,.35,bend))*qt_Opacity;
}

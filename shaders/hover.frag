#version 440
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 tint;
    vec2 resolution;
    vec2 pointer;
    float radius;
    float pitch;
    float strength;
};
float b2(vec2 p){vec2 b=mod(floor(p),2.);return 2.*abs(b.x-b.y)+b.y;}
float b8(vec2 p){return (16.*b2(p)+8.*b2(floor(p*.5))+b2(floor(p*.25)))/64.;}
void main(){
    vec2 px=floor(qt_TexCoord0*resolution)+.5;
    vec2 p=px/resolution;
    float aspect=resolution.x/max(1.,resolution.y);
    float d=length((p-pointer)*vec2(aspect,1.));
    float fall=exp(-d*4.6);
    vec2 cell=(floor(px/pitch)+.5)*pitch;
    float dc=length(px-cell)/pitch;
    float order=b8(px);
    float dot=1.-smoothstep(.15,.33,dc);
    float a=(fall*.38+fall*dot*.72)*strength;
    vec2 q=abs(p-.5)*resolution-(resolution*.5-radius);
    float mask=1.-smoothstep(radius-.8,radius+.4,length(max(q,vec2(0.))));
    a*=mask;
    fragColor=vec4(tint.rgb*a,a)*qt_Opacity;
}

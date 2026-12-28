#version 440
// Text redrawn in round dots, from blue through light jade to jade.
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float pitch;
    vec2 resolution;
    vec4 blue;
    vec4 mint;
    vec4 jade;
    vec4 ink;
    float glint;
};
layout(binding=1) uniform sampler2D source;
void main(){
    vec2 px=floor(qt_TexCoord0*resolution)+.5;
    vec2 c=(floor(px/pitch)+.5)*pitch;
    vec2 e=vec2(.25,.25)*pitch/resolution,p=c/resolution;
    float lit=.25*(texture(source,p+e).a+texture(source,p-e).a+texture(source,p+vec2(e.x,-e.y)).a+texture(source,p+vec2(-e.x,e.y)).a);
    // Dots of three pixels need a wider gap to read as dots.
    bool tiny=pitch<4.;
    float r=(tiny?.42:.5)*sqrt(lit),aa=tiny?.12:min(.30,.55/pitch);
    float a=(1.-smoothstep(r-aa,r+aa,length(px-c)/pitch))*smoothstep(.10,.16,lit);
    // Two pixels cannot hold a round dot, so one bright pixel stands for it.
    vec2 cell=mod(floor(px),pitch);
    if(pitch<3.)a=smoothstep(.10,.16,lit)*(cell.x+cell.y<.5?1.:cell.x+cell.y<1.5?.86:.62);
    float t=p.x;
    vec3 col=t<.55?mix(blue.rgb,mint.rgb,t/.55):mix(mint.rgb,jade.rgb,(t-.55)/.45);
    col=mix(col,ink.rgb,.75*exp(-pow((t+.18*p.y-glint)/.07,2.)));
    fragColor=vec4(col*a,a)*qt_Opacity;
}

#include "../BubbleDepth.hlsl"

#define _PI 3.14159265
#define _RedSampleWL 630
#define _GreenSampleWL 530
#define _BlueSampleWL 465

float _FilmDepth = 350;
float4 _FilmDepthMap_ST;
TEXTURE2D(_FilmDepthMap);
SAMPLER(sampler_FilmDepthMap);

float _N0 = 1.0;
float _N1 = 1.7;
float _N2 = 1.3;

bool _BubbleDepth = 0;

/*
    Computes the wave amplitude of the reflected portion of s-polarized light 
    when the light enters a new medium (as a proportion of the incoming light wave's amplitude).
    
    Depends on incoming light angle, reflected light angle, and both material's reflection coeffecients. 

    Part of the Fresnel Equations. 
*/
float R_s(float thetaI, float thetaJ, float ni, float nj)
{
    return 
    ((ni*cos(thetaI)) - (nj*cos(thetaJ)))
    /
    ((ni*cos(thetaI)) + (nj*cos(thetaJ)));
}

/*
    Computes the wave amplitude of the transmitted portion of s-polarized light 
    when the light enters a new medium (as a proportion of the incoming light wave's amplitude).
    
    Depends on incoming light angle, reflected light angle, and both material's reflection coeffecients. 

    Part of the Fresnel Equations.
*/
float T_s(float thetaI, float thetaJ, float ni, float nj)
{
    return
    (2*ni*cos(thetaI))
    /
    ((ni*cos(thetaI)) + (nj*cos(thetaJ)));
}

/*
    Computes the wave amplitude of the reflected portion of p-polarized light 
    when the light enters a new medium (as a proportion of the incoming light wave's amplitude).
    
    Depends on incoming light angle, reflected light angle, and both material's reflection coeffecients. 

    Part of the Fresnel Equations.
*/
float R_p(float thetaI, float thetaJ, float ni, float nj)
{
    return
    ((nj*cos(thetaI)) - (ni*cos(thetaJ)))
    /
    ((ni*cos(thetaJ)) + (nj*cos(thetaI)));
}

/*
    Computes the wave amplitude of the transmitted portion of p-polarized light 
    when the light enters a new medium (as a proportion of the incoming light wave's amplitude).
    
    Depends on incoming light angle, reflected light angle, and both material's reflection coeffecients. 

    Part of the Fresnel Equations.
*/
float T_p(float thetaI, float thetaJ, float ni, float nj)
{
    return
    (2*ni*cos(thetaI))
    /
    ((ni*cos(thetaJ)) + (nj*cos(thetaI)));
}

/*
    Represents a light wave's phase shift while travelling through a thin-film
    depending on the light's wavelength (nm), theta 1, and thin film depth (nm).

    Samples all 3 RGB wavelengths at once and returns a float3 
*/
float3 PhaseShift(float theta1, float2 uv)
{
    float depth;

    if(!_BubbleDepth)
    {
        uv = TRANSFORM_TEX(uv, _FilmDepthMap);
        depth = _FilmDepth * SAMPLE_TEXTURE2D(_FilmDepthMap, sampler_FilmDepthMap, uv);
    }
    else
    {
        depth = _FilmDepth * min(GetDepthMult(uv, 10, 0.025), 1);
    }

    float numerator = 4 * _PI * _N1 * depth * cos(theta1);
    // Note - delta term has been removed, the the fresnel coeffecients already account for the 180 degree shift
    //float delta10 = _N1>_N0? 0:_PI;
    //float delta12 = _N1>_N2? 0:_PI;
    //float delta = delta10 + delta12;

    float phaseR = (numerator/_RedSampleWL);// + delta;
    float phaseG = (numerator/_GreenSampleWL);// + delta;
    float phaseB = (numerator/_BlueSampleWL);// + delta;

    return float3(phaseR, phaseG, phaseB);
}

/*
    Computes the final reflected intensity for a given wavelength of light (0-1).
*/
float I_R(float wavelength, float theta0, float theta2, float alphaS, float betaS, float alphaP, float betaP, float phase)
{
    //Final Formula S
    float unscaledS = 
    (abs(betaS) * abs(betaS))
    /
    ((abs(alphaS) * abs(alphaS)) - (2*alphaS*cos(phase)) + 1);

    //Final Formula P
    float unscaledP = 
    (abs(betaP) * abs(betaP))
    /
    ((abs(alphaP) * abs(alphaP)) - (2*alphaP*cos(phase)) + 1);

    //Average the S and P portions then scale
    float unscaledSP = (unscaledS + unscaledP) / 2;
    float scaleFactor = 
        (_N2*cos(theta2))
        /
        (_N0*cos(theta0));
    float I_T = unscaledSP * scaleFactor;

    //One-minus to get the reflected amount
    return 1 - I_T;
}

/*
    Runs the thin-film calculations for R, G, and B, then combines them into a 3-component vector (fresnel term).
*/
half3 TFI_Fresnel(float theta0, float2 uv)
{
    //Angles
    float theta1 = asin((_N0*sin(theta0))/_N1);
    float theta2 = asin((_N0*sin(theta0))/_N2);

    //Phase Shift
    float3 phase = PhaseShift(theta1, uv);
    
    //Fresnel Equations
    float alphaS = R_s(theta1, theta0, _N1, _N0) * R_s(theta1, theta2, _N1, _N2);
    float betaS = T_s(theta0, theta1, _N0, _N1) * T_s(theta1, theta2, _N1, _N2);
    float alphaP = R_p(theta1, theta0, _N1, _N0) * R_p(theta1, theta2, _N1, _N2);
    float betaP = T_p(theta0, theta1, _N0, _N1) * T_p(theta1, theta2, _N1, _N2);

    //Final Color
    float red  = I_R(_RedSampleWL, theta0, theta2, alphaS, betaS, alphaP, betaP, phase.x);
    float green  = I_R(_GreenSampleWL, theta0, theta2, alphaS, betaS, alphaP, betaP, phase.y);
    float blue  = I_R(_BlueSampleWL, theta0, theta2, alphaS, betaS, alphaP, betaP, phase.z);

    return half3(red, green, blue);
}
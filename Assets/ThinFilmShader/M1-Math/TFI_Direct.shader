Shader "Custom/TFI"
{
    Properties
    {
        _FilmDepth("Film Depth (nm)", Float) = 350
        _N1("Thin Film IOR (N1)", Float) = 1.7
        _N2("Internal IOR (N2)", Float) = 1.3
        _Angle("Incident Angle (rads)", Float) = 0.785
        
        //Testing
        [Toggle] _DebugAngle("Enable Custom Angle (rads)", Float) = 0
        _AngleChangeZ("Angle Change (multiplier)", Float) = 0
        _DepthChangeZ("Depth Change (multiplier)", Float) = 0
        [Toggle] _DebugPhi("Debug Mode cos(phi)", Float) = 0
        [Toggle] _DebugAlpha("Debug Mode (alpha)", Float) = 0
        [Toggle] _DebugBeta("Debug Mode (beta)", Float) = 0

        _ColorMult("Color Multiplier (for per-channel viewing)", Vector) = (1, 1, 1, 1)
    }

    SubShader
    {
        Tags { "RenderType" = "Opaque" "RenderPipeline" = "UniversalPipeline" }

        Pass
        {
            HLSLPROGRAM

            #pragma vertex vert
            #pragma fragment frag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
                float2 uv : TEXCOORD0;
                half3 normal : NORMAL;
            };

            struct Varyings
            {
                float4 positionHCS : SV_POSITION;
                float3 positionWS : TEXCOORD1;
                half3 normalWS : TEXCOORD2;
                float2 uv : TEXCOORD0;
            };

            TEXTURE2D(_BaseMap);
            SAMPLER(sampler_BaseMap);

            CBUFFER_START(UnityPerMaterial)
                half4 _BaseColor;
                float4 _BaseMap_ST;
                float _FilmDepth;
                float _N1;
                float _N2;
                float _Angle;
                float _DebugAngle;

                float _AngleChangeZ;
                float _DepthChangeZ;
                float _DebugPhi;
                float _DebugAlpha;
                float _DebugBeta;

                float4 _ColorMult;
            CBUFFER_END

            Varyings vert(Attributes IN)
            {
                Varyings OUT;
                OUT.positionHCS = TransformObjectToHClip(IN.positionOS.xyz);
                OUT.positionWS = TransformObjectToWorld(IN.positionOS.xyz);
                OUT.normalWS = TransformObjectToWorldNormal(IN.normal);
                OUT.uv = TRANSFORM_TEX(IN.uv, _BaseMap);
                return OUT;
            }

            #define PI 3.14159265

            #define redWL 630
            #define greenWL 530
            #define blueWL 465

            #define N0 1

            float PhiS(float thetaI, float thetaJ, float ni, float nj)
            {
                //rs
                return 
                ((ni*cos(thetaI)) - (nj*cos(thetaJ)))
                /
                ((ni*cos(thetaI)) + (nj*cos(thetaJ)));
            }

            float TauS(float thetaI, float thetaJ, float ni, float nj)
            {
                //ts
                return
                (2*ni*cos(thetaI))
                /
                ((ni*cos(thetaI)) + (nj*cos(thetaJ)));
            }

            float PhiP(float thetaI, float thetaJ, float ni, float nj)
            {
                //rp
                return
                ((nj*cos(thetaI)) - (ni*cos(thetaJ)))
                /
                ((ni*cos(thetaJ)) + (nj*cos(thetaI)));
            }

            float TauP(float thetaI, float thetaJ, float ni, float nj)
            {
                //tp
                return
                (2*ni*cos(thetaI))
                /
                ((ni*cos(thetaJ)) + (nj*cos(thetaI)));
            }

            float3 PhaseShift(float theta1, float worldZ)
            {
                float depth = _FilmDepth + (_DepthChangeZ * worldZ);

                float numerator = 4 * PI * _N1 * depth * cos(theta1);
                float delta10 = _N1>N0? 0:PI;
                float delta12 = _N1>_N2? 0:PI;
                float delta = delta10 + delta12;

                float phaseR = (numerator/redWL) + delta;
                float phaseG = (numerator/greenWL) + delta;
                float phaseB = (numerator/blueWL) + delta;

                return float3(phaseR, phaseG, phaseB);
            }

            float GetColor(float wavelength, float theta0, float theta2, float alphaS, float betaS, float alphaP, float betaP, float phase)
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

                //Average and Scale
                float averaged = (unscaledS + unscaledP) / 2;
                float scaled = averaged * 
                (
                    (_N2*cos(theta2))
                    /
                    (N0*cos(theta0))
                );

                //Return one minus
                return 1 - scaled;
            }

            half4 TFIColor(Varyings IN)
            {
                Light light = GetAdditionalLight(0, IN.positionWS);

                //Get half vector
                float3 lightDir = light.direction;
                float3 viewDir = normalize(_WorldSpaceCameraPos - IN.positionWS);
                float3 halfDir = normalize(lightDir + viewDir);
                
                //Angles
                //float theta0 = _Angle;acos(dot(viewDir, halfDir)); // incident light angle from 0-pi/2, 0 is perp.
                float theta0;
                if(_DebugAngle)
                {
                    theta0 = _Angle + (_AngleChangeZ * IN.positionWS.z);
                }
                else 
                {
                    theta0 = acos(dot(viewDir, halfDir)); // incident light angle from 0-pi/2, 0 is perp.
                }
                float theta1 = asin((N0*sin(theta0))/_N1);
                float theta2 = asin((N0*sin(theta0))/_N2);

                //Phase Shift
                float3 phase = PhaseShift(theta1, IN.positionWS.z); //phi
                
                //Fresnel Equations
                float alphaS = PhiS(theta1, theta0, _N1, N0) * PhiS(theta1, theta2, _N1, _N2);
                float betaS = TauS(theta0, theta1, N0, _N1) * TauS(theta1, theta2, _N1, _N2);
                float alphaP = PhiP(theta1, theta0, _N1, N0) * PhiP(theta1, theta2, _N1, _N2);
                float betaP = TauP(theta0, theta1, N0, _N1) * TauP(theta1, theta2, _N1, _N2);

                //Final Color
                float red  = GetColor(redWL, theta0, theta2, alphaS, betaS, alphaP, betaP, phase.x);
                float green  = GetColor(greenWL, theta0, theta2, alphaS, betaS, alphaP, betaP, phase.y);
                float blue  = GetColor(blueWL, theta0, theta2, alphaS, betaS, alphaP, betaP, phase.z);

                if (_DebugPhi > 0.5)
                {
                    return half4(cos(phase.r), cos(phase.g), cos(phase.b), 1);
                }
                else if(_DebugAlpha > 0.5)
                {
                    //**Not necessarily the same as post-blend**
                    return (alphaS + alphaP) / 2;
                }
                else if(_DebugBeta > 0.5)
                {
                    //**Not necessarily the same as post-blend**
                    return (betaS + betaP) / 2;
                }
                else return half4(red, green, blue, 1);
            }

            half4 frag(Varyings IN) : SV_Target
            {
                half4 color = TFIColor(IN);

                //half4 color = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, IN.uv) * _BaseColor;
                return color * _ColorMult;
            }
            ENDHLSL
        }
    }
}

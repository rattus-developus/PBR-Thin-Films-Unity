#include "Packages/com.unity.render-pipelines.core/ShaderLibrary/Hashes.hlsl"

float Unity_SimpleNoise_ValueNoise_Deterministic_float (float2 uv)
{
    float2 i = floor(uv);
    float2 f = frac(uv);
    f = f * f * (3.0 - 2.0 * f);
    uv = abs(frac(uv) - 0.5);
    float2 c0 = i + float2(0.0, 0.0);
    float2 c1 = i + float2(1.0, 0.0);
    float2 c2 = i + float2(0.0, 1.0);
    float2 c3 = i + float2(1.0, 1.0);
    float r0; Hash_Tchou_2_1_float(c0, r0);
    float r1; Hash_Tchou_2_1_float(c1, r1);
    float r2; Hash_Tchou_2_1_float(c2, r2);
    float r3; Hash_Tchou_2_1_float(c3, r3);
    float bottomOfGrid = lerp(r0, r1, f.x);
    float topOfGrid = lerp(r2, r3, f.x);
    float t = lerp(bottomOfGrid, topOfGrid, f.y);
    return t;
}

float GetDepthMult(float2 uv, float scale, float speed)
{
    float heightMod = 1 - uv.y;

    uv.y += _Time.y * speed;
    uv *= scale;
    return Unity_SimpleNoise_ValueNoise_Deterministic_float(uv) + (heightMod);
} 
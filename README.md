# Thin-Film Interference in Unity URP

<p align="center">
  <img src="images/hero.png" alt="Thin-film material on a sphere, rotating under a light" width="600">
</p>

## Contents

- [**Overview**](#overview): what thin-film interference is, the project, and the approach

- [**Part 1: Deriving the Function**](#part-1-deriving-the-function): calculating thin-film reflectance at a single point

- [**Part 2: Shader Integration**](#part-2-shader-integration): putting the math into Unity's URP Lit shader

- [**Part 3: Extras & Closing Thoughts**](#part-3-extras--closing-thoughts): the bubble effect, porting to other Unity versions and engines, limitations and references


<br>

---
# Overview

## What is thin-film interference?

[*Thin-film interference*](https://en.wikipedia.org/wiki/Thin-film_interference) is the cause of the shifting color pattern seen on soap bubbles, oil slicks, and oxidized metals like bismuth. It happens when light reflects off both the top and bottom of a transparent layer only a few hundred nanometers thick. The reflected waves overlap, and depending on the film's thickness and the viewing/lighting angle, some wavelengths (colors) are amplified while others are suppressed. 

<p align="center">
  <img src="images/soap-bubble.jpg" alt="Soap bubble surface" height="180">
  <img src="images/diesel-spill.jpg" alt="Diesel spill on a road" height="180">
  <img src="images/bismuth-crystal.jpg" alt="Bismuth crystal" height="180">
  <br>
  <sub>Soap bubble (Karl Gaff, CC BY 4.0), diesel spill (John, CC BY-SA 2.5), bismuth crystal (Dschwen, CC BY 2.5). All via Wikimedia Commons.</sub>
</p>

## Project Overview

This project implements the thin-film interference math from Bacterius' article [*Thin Film Interference for Computer Graphics*](https://gamedev.net/tutorials/programming/graphics/thin-film-interference-for-computer-graphics-r2962) inside Unity's URP Lit shader, along with supplemental educational materials. The main focus is keeping the effect simple and understandable at an undergraduate level while giving up as little realism as possible. A secondary focus is integrating cleanly with Unity's Lit shader, maintaining most of its important built-in features.

The project was built and tested in **Unity 6000.3.19f1** (URP 17.3.0).

## Code Modules

The shader code is split into three modules. A module is simply a folder in the project hierarchy, `Assets/ThinFilmShader/<module>/` (for example, `Assets/ThinFilmShader/M1-Math/`). The modules exist purely to separate the code; the demo scenes are not tied to any particular module.

- **M1 - Thin-Film Math:** The key math on its own, translated to HLSL. This is the most reusable part of the project: the core function in `TFI_Math.hlsl` can be ported to any graphics pipeline that uses a Fresnel term.
- **M2 - Unity Integration:** A Unity-specific implementation that plugs the M1 function into the URP forward Lit shader. This code is tied to the Unity/URP version above.
- **M3 - Extras:** Additional effects built on top of the shader, currently the animated soap-bubble effect.

## Approach

The rest of this README is a crash course explanation of the project and the process used to arrive at the final result. It assumes a basic working knowledge of shaders, BRDFs, trigonometry and vectors, plus some familiarity with complex numbers (Euler's formula, ‘eiφ=cos⁡φ+isin⁡φ‘`e^{i\varphi} = \cos\varphi + i\sin\varphi`‘eiφ=cosφ+isinφ‘) and geometric series.

The organization of this README mimics that of the included modules:

1. **Approximate the thin-film math at a single point.** Write a mathematical function that approximates thin film interference at a single point on a surface given info about that surface (similar to how a fragment shader might).

2. **Plug that function into a BRDF.** In a standard BRDF, the Fresnel term decides how much light is reflected at a given angle. Replacing the Fresnel term with a thin-film function renders the effect while leaving the rest of the lighting model unchanged.

3. **Extend the effect.** Build on the thin-film shader with extras, such as an animated soap-bubble effect.

<br>

---
# Part 1: Deriving the Function 

> **Associated Module: M1 - Thin-Film Math**

<p align="center">
  <img src="images/math-diagram.png" alt="Flowchart of the full thin-film calculation" width="650"><br>
  <sub><b>Figure 1</b>: The full calculation, from the light angles to the final reflected intensity. See below for a full breakdown of the math involved, starting with refraction angles.</sub>
</p>

The calculation follows [Bacterius' derivation](https://gamedev.net/tutorials/programming/graphics/thin-film-interference-for-computer-graphics-r2962) for a single film layer. The general idea is to calculate the total amount of light that makes it through the film and into the object. Each time light bounces inside the film, a little more of it escapes into the object, so the total is the sum over every bounce: a geometric series (infinite sum). Due to the conservation of energy (and our assumption that no light is absorbed), we can subtract the total transmitted amount from 1 to get the total reflected amount. This may seem more roundabout than just calculating the reflected amount from the start, but it actually makes the math a bit simpler.

The full implementation is in `Assets/ThinFilmShader/M1-Math/TFI_Math.hlsl`

### 1. Light angles (Snell's law)

<p align="center">
  <img src="images/layers.png" alt="Light entering a single thin film, with labeled layers and angles" width="480"><br>
  <sub><b>Figure 2</b>: The three layers and the light's angle in each. Image: Bacterius, <a href="https://gamedev.net/tutorials/programming/graphics/thin-film-interference-for-computer-graphics-r2962">GameDev.net</a></sub> 
</p>

```math
\theta_x = \arcsin\!\left(\frac{n_0 \sin\theta_0}{n_x}\right)
```

Every step of this calculation requires knowing what angle the light is travelling at in different parts of the thin-film system, so we will start there. θ₀ is the angle the light arrives at (incident light angle), measured as the angular difference between the surface normal and incident ray. Light bends as it enters a new material, so θₓ gives its angle inside the film (θ₁) and inside the object (θ₂). This is Snell's law, $`n_0 \sin\theta_0 = n_x \sin\theta_x`$, solved for θₓ.

In Figure 2, θ₀ is the angle of the red ray of incident light, θ₁ is the angle of the purple rays inside the thin film, and θ₂ is the angle of the blue transmitted T rays on the bottom.

### 2. Reflection and transmission at each boundary (Fresnel equations)

```math
\alpha = \rho_{1|0}\,\rho_{1|2}
\qquad\qquad
\beta = \tau_{0|1}\,\tau_{1|2}
\qquad\qquad
\rho_{i|j} = r_{s/p}
\qquad\qquad
\tau_{i|j} = t_{s/p}
```

```math
r_s = \frac{n_i\cos\theta_i - n_j\cos\theta_j}{n_i\cos\theta_i + n_j\cos\theta_j}
\qquad
t_s = \frac{2n_i\cos\theta_i}{n_i\cos\theta_i + n_j\cos\theta_j}
```

```math
r_p = \frac{n_j\cos\theta_i - n_i\cos\theta_j}{n_i\cos\theta_j + n_j\cos\theta_i}
\qquad
t_p = \frac{2n_i\cos\theta_i}{n_i\cos\theta_j + n_j\cos\theta_i}
```

<sub>If equations appear duplicated or jumbled, a browser extension (often dark mode or ad blockers) may be interfering with GitHub's math rendering; try disabling extensions or opening the page in a private window.</sub>

Each time a light wave meets a boundary between medium *i* and medium *j*, it splits into two waves: one reflected (ρ) and the other transmitted into medium j (τ). We know from the conservation of energy that the power of the original light wave is split between the two (ignoring the small amount that is absorbed). The Fresnel equations tell us the amplitude of each new wave as a fraction of the original wave's amplitude, which depends on a special property of *i* and *j*'s materials: the refractive index.

[The Fresnel equations](https://en.wikipedia.org/wiki/Fresnel_equations) are different for the two polarizations of light, s and p. [Light polarization](https://en.wikipedia.org/wiki/Polarization_(waves)) is out-of-scope here, so all you need to know is that we will need to calculate once each for s and p, then average our results because we are assuming equal amounts of each. In other words, r is the fraction of the incoming wave's amplitude that bounces back, and t is the fraction that continues into the next medium. Because they describe amplitude rather than power, r and t don't simply add up to 1: the reflected power is r², and the transmitted power needs an extra correction (the beam ratio, covered in step 4).

We use the Fresnel equations to create useful variables alpha (**α**) and beta (**β**). They are a bit less intuitive, but are essential for summing up repeated light bounces in our final equation. They roughly represent the following:

- **β** is what a wave picks up getting into and out of the film: transmit in (0→1), then out (1→2).
- **α** is what a wave picks up on each round trip inside the film: reflect off the bottom (1→2), then off the top (1→0).

### 3. Phase shift

```math
\varphi = \left[\frac{2\pi}{\lambda}\left(2\,n_1\,\delta\cos\theta_1\right) + \Delta\right]
\qquad\qquad
\Delta = \Delta_{1|0} + \Delta_{1|2}
\qquad\qquad
\Delta_{i|j} = \begin{cases} 0 & \text{if } n_i > n_j \\ \pi & \text{if } n_i < n_j \end{cases}
```
Note - δ\deltaδ here represents the thin-film thickness/depth in nanometers, and λ represents the wavelength of the incoming light in nanometers. These two units cancel out.

> **Note on Δ:** The shader code does **not** add the Δ term. During development, it turned out that Δ double-counts the phase change: the signed Fresnel reflection coefficients in α already go negative when light reflects off a denser medium, which is the same half-wave flip. The code was edited to leave Δ out. It is kept here because it is part of the original derivation and is useful for understanding where the phase flip comes from.

Now that we know the magnitude of each reflected wave, we must consider phase. Knowing the phase of a light wave after each bounce is essential because it will determine [*how it interferes with other waves*](https://en.wikipedia.org/wiki/Wave_interference) of (approximately) the same color/wavelength. If the reflections of a specific color tend to line up in phase, that color is amplified. If they tend to be out of phase, they cancel out and that color is suppressed. This is the main driving factor behind thin film interference.

φ is the phase shift between consecutive bounces in the thin film: how far out of step each wave is from the one before it. Each round trip adds the same extra distance, $`2\,n_1\,\delta\cos\theta_1`,and, and ,and`\frac{2\pi}{\lambda}`$ converts that distance into a phase. Each part of the distance term has a role:

- **2δ** is the trip down and back up through the film.
- **n₁** accounts for light moving slower inside the film, which makes that distance count for more.
- **cos θ₁** accounts for the angle. The slanted path inside the film is longer, but the wave it is compared against also travels further outside the film, so the net difference shrinks as the angle gets steeper. Δ adds a half-wave flip for each [*reflection off a denser medium*](https://en.wikipedia.org/wiki/Reflection_phase_change). Because φ depends on the wavelength λ, this is the step that makes different colors behave differently. See [*this link*](https://en.wikipedia.org/wiki/Visible_spectrum) for more info on the correlation between wavelength and visible color of light. 

### 4. Putting it all together

```math
I_T = \frac{n_2\cos\theta_2}{n_0\cos\theta_0}\left|\,\beta\sum_{k=0}^{\infty}\left(\alpha e^{i\varphi}\right)^k\right|^2
= \frac{n_2\cos\theta_2}{n_0\cos\theta_0}\left|\frac{\beta}{1-\alpha e^{i\varphi}}\right|^2
```

```math
I_T = \left(\frac{n_2\cos\theta_2}{n_0\cos\theta_0}\right)\frac{|\beta|^2}{|\alpha|^2 - 2\alpha\cos\varphi + 1}
```

```math
I_R = 1 - I_T
\qquad\qquad
F(\mathbf{v},\mathbf{h}) = I_R
```

The *k*-th wave to pass through the film has amplitude $`\beta\alpha^k`andphase and phase andphase`k\varphi`.Addingeverywavetogetherformsageometricseries,anditssquaredmagnitudesimplifiesto. Adding every wave together forms a geometric series, and its squared magnitude simplifies to .Addingeverywavetogetherformsageometricseries,anditssquaredmagnitudesimplifiestoI_T,thefractionoflighttransmittedintotheobject.Themodelassumesnolightisabsorbed,sotherestisreflected:, the fraction of light transmitted into the object. The model assumes no light is absorbed, so the rest is reflected: ,thefractionoflighttransmittedintotheobject.Themodelassumesnolightisabsorbed,sotherestisreflected:I_R$, which can be used to replace the Fresnel term in a BRDF.

The leading fraction is the **beam ratio**, an energy correction for light passing into the object (it changes speed and its beam changes width as it bends). It's only needed because the formula is written for transmitted light; for reflected light, it cancels out.

The shader evaluates IRI_RIR​ at three wavelengths, 630 nm (red), 530 nm (green) and 465 nm (blue), and averages the s and p results. Each result becomes the reflectance of one RGB channel, since a shader outputs color as red, green and blue rather than as a full spectrum. Sampling only one point per channel is cheap, but it ignores how reflectance changes between those points, which causes the color banding described under [Assumptions and limitations](#assumptions-and-limitations).

### The Desmos graph

<p align="center">
  <img src="images/desmos-graph.png" alt="Desmos graph of thin-film reflectance across the visible spectrum" width="500">
  <br/><sub><b>Figure 3</b>: Desmos graph of thin-film reflectance across the visible spectrum.</sub>
</p>

[This Desmos graph](https://www.desmos.com/calculator/5wcoebnlgz) runs the same math with no code, which makes it useful for building intuition and testing values.

The x-axis is the wavelength of light in nanometers (λ) and the y-axis is the ratio of reflected light amount from 0-1 (0 = no light reflected, 1 = perfect mirror). The three colored S M L curves in the box are the eye's cone response functions; they represent what color(s) a typical human eye sees based on wavelength. The boxes on the right represent the current reflected amount at each of the RGB sample wavelengths, along with a rendering of the current reflected color using the three RGB values. The green dotted curve is the actual thin-film math; it shows the reflected amount ratio calculated across the entire visible wavelength spectrum.

**Graph Controls**

To experiment with the graph, adjust the input variables listed below under the "Controls" tab.
- θ0\theta_{0}θ0​: incoming light angle in radians (0 = perpendicular to the surface, pi/2 = parallel to the surface)
- n0n_{0}n0​, n1n_{1}n1​, n2n_{2}n2​: the refractive indices of the involved materials (outer material, film material, inner material). n0n_{0}n0​ is typically 1 (air), while typical values for n1n_{1}n1​ and n2n_{2}n2​ can range from 1.3 to 2.5
- d:d:d: the depth of the thin film in nanometers

<br>

---
# Part 2: Shader Integration

> **Associated Module: M2 - Unity Integration**

Now that we have a drop-in replacement for a BRDF's Fresnel term (the `TFI_Fresnel()` function in M1's `TFI_Math.hlsl`), we need to find a way to insert it into Unity's URP Lit shader. TFI_Fresnel() only takes the incident angle and the surface UV; its other inputs (the refractive indices and film thickness) come from the material's properties.

## Extending the Lit shader without breaking it

URP's `Lit.shader` pulls in a tree of `.hlsl` include files, and the Fresnel term sits several levels down. Editing Unity's package files directly would affect every Lit material and be overwritten on updates. 

Instead, this project copies every shader file in that tree, so a completely separate thin-film version of the Lit shader can exist alongside the default one. Copying the whole tree is necessary because some data, such as `NoV` (seen later), has to be passed between files that Unity's versions don't connect. It also keeps the thin-film shader cleanly separated from Unity's default.

```mermaid
graph TD
    S["TFI_Lit.shader<br/>Includes + properties"]
    GUI["TFI_LitShaderGUI.cs<br/>Custom inspector"]
    LI["TFI_LitInput.hlsl<br/>Includes only"]
    FP["TFI_LitForwardPass.hlsl<br/>Passes uv to InputData"]
    CO["TFI_Core.hlsl<br/>Includes only"]
    IN["TFI_Input.hlsl<br/>uv added to InputData"]
    LG["TFI_Lighting.hlsl<br/>Direct specular Fresnel"]
    BR["TFI_BRDF.hlsl<br/>Env specular Fresnel"]
    GI["TFI_GlobalIllumination.hlsl<br/>uv, NoV params added"]
    TM["TFI_Math.hlsl<br/>TFI_Fresnel() Fresnel"]
    BD["BubbleDepth.hlsl<br/>Film depth source"]
    U1["Unity libs<br/>Unchanged"]
    U2["Unity libs<br/>Unchanged"]

    S --> LI
    S --> FP
    S -.-> GUI
    LI --> U1
    LI --> CO --> IN
    FP --> LG
    LG --> BR --> TM --> BD
    LG --> GI
    LG --> U2

    classDef incl  fill:#e3f5ee,stroke:#3aa57f,color:#0f4a3a;
    classDef prop  fill:#fde9ef,stroke:#d4577e,color:#6b1a33;
    classDef calc  fill:#fcece6,stroke:#dc6a3e,color:#6b2410;
    classDef new   fill:#eeecfc,stroke:#7b6fd8,color:#2e2878;
    classDef stock fill:#f1efe9,stroke:#b9b4a8,color:#5a564e;
    class S,LI,CO incl;
    class FP,IN,GI prop;
    class LG,BR calc;
    class GUI,TM,BD new;
    class U1,U2 stock;
```

| Color | Type of change | Files |
|---|---|---|
| Green | **Includes only.** Copied from URP; only the `#include` paths were renamed | `TFI_Lit.shader`, `TFI_LitInput`, `TFI_Core` |
| Pink | **Propagation.** Function signatures and structs changed so `uv` / `NoV` reach the lighting code; nothing new is calculated | `TFI_LitForwardPass`, `TFI_Input`, `TFI_GlobalIllumination` |
| Orange | **New computation.** URP's Fresnel approximation is replaced with the thin-film result | `TFI_Lighting` (direct specular), `TFI_BRDF` (environment specular) |
| Purple | **New file** | `TFI_Math`, `BubbleDepth`, `TFI_LitShaderGUI.cs` |
| Grey | **Unity's files, unchanged** | URP / Core RP libraries |

<sub>Dashed arrow: the shader names `TFI_LitShaderGUI` as its `CustomEditor`; it isn't an include.</sub>

## Direct specular

Direct specular is the reflection of lights in the scene: the small, usually white highlight on smooth or shiny materials. With the thin film, that highlight takes on the film's color.

The Fresnel term is applied in `LightingPhysicallyBased`, once per light. For direct light, the angle that matters is between the view direction and the half vector (the microfacet normal) which is why VoH is used as θ₀ here.

```hlsl
// Original: Lighting.hlsl, LightingPhysicallyBased(), line 60
// brdfData.specular is the base reflectance (F0) used as the Fresnel term
brdf += brdfData.specular * DirectBRDFSpecular(brdfData, normalWS, lightDirectionWS, viewDirectionWS);
```

```hlsl
// Modified: TFI_Lighting.hlsl, lines 61–65
float3 lightDirectionWSFloat3 = float3(lightDirectionWS);
float3 halfDir = SafeNormalize(lightDirectionWSFloat3 + float3(viewDirectionWS)); // half vector
half VoH = saturate(dot(viewDirectionWS, halfDir));        // cosine of the incident angle
half3 filmColor = TFI_Fresnel(acos(VoH), uv);              // thin-film reflectance (RGB)
brdf += filmColor * DirectBRDFSpecular(brdfData, normalWS, lightDirectionWS, viewDirectionWS);
```

## Environment specular

Environment specular is the reflection of the surroundings (skybox and reflection probes). Here, URP doesn't store Fresnel as a single value. It approximates it with a blend:

```hlsl
// Original: BRDF.hlsl, EnvironmentBRDFSpecular(), lines 157–161 (Fresnel on line 160)
half3 EnvironmentBRDFSpecular(BRDFData brdfData, half fresnelTerm)
{
    float surfaceReduction = 1.0 / (brdfData.roughness2 + 1.0);
    // Blend from F0 (facing) to a grazing color, weighted by fresnelTerm = (1 - NoV)^4
    return half3(surfaceReduction * lerp(brdfData.specular, brdfData.grazingTerm, fresnelTerm));
}
```

Note that the `fresnelTerm` variable in Unity's original implementation is actually just a blend weight. The actual Fresnel reflectance is the whole `lerp`, so the thin-film function replaces the entire `lerp`. To do that, the function needs two things the original signature doesn't provide: the actual viewing angle (`NoV`) and the surface UV (to read the film thickness map). So a new overload is added that takes both. The original is kept because URP's clear-coat code still calls it.

```hlsl
// Modified: TFI_BRDF.hlsl, lines 166–172
half3 EnvironmentBRDFSpecular(BRDFData brdfData, half fresnelTerm, half NoV, float2 uv)
{
    float surfaceReduction = 1.0 / (brdfData.roughness2 + 1.0);

    half3 filmColor = TFI_Fresnel(acos(NoV), uv);   // replaces the lerp above
    return half3(surfaceReduction, surfaceReduction, surfaceReduction) * filmColor;
}
```

The caller, `GlobalIllumination()` in `TFI_GlobalIllumination.hlsl` (line 519, same line as the original), passes `NoV` and `uv` through `EnvironmentBRDF`.

With the Fresnel term inserted at those two locations, the shader is complete and we have accomplished the final thin film effect shown at the beginning of this README.

## Changed files

| File | Change |
|---|---|
| `TFI_Math.hlsl` | **New.** The thin-film math (`TFI_Fresnel`) and its material properties |
| `TFI_BRDF.hlsl` | Includes `TFI_Math.hlsl`; new `EnvironmentBRDFSpecular` overload using the film |
| `TFI_Lighting.hlsl` | Direct specular uses the film; passes `uv` to lighting and GI |
| `TFI_GlobalIllumination.hlsl` | `GlobalIllumination` takes `uv` and passes `NoV` and `uv` on |
| `TFI_Input.hlsl` | Adds `float2 uv` to the `InputData` struct |
| `TFI_Core.hlsl` | Includes `TFI_Input.hlsl` instead of Unity's `Input.hlsl` |
| `TFI_LitInput.hlsl` | Includes `TFI_Core.hlsl` instead of Unity's `Core.hlsl` |
| `TFI_LitForwardPass.hlsl` | Includes `TFI_Lighting.hlsl`; sets `inputData.uv` |
| `TFI_Lit.shader` | Copy of `Lit.shader` with thin-film properties; forward pass uses the files above |
| `TFI_LitShaderGUI.cs` | Custom material inspector: thin-film settings on top, Unity's Lit settings below |

<br>

---
# Part 3: Extras & Closing Thoughts

## Extra effect: soap bubbles

> **Associated Module: M3 - Extras**

<p align="center">
  <img src="images/bubble.gif" alt="Transparent soap bubble with shifting thin-film colors" width="500">
  <br/><sub><b>Figure 4</b>: Transparent soap bubble with shifting thin-film colors</sub>
</p>

This effect highlights one of the key benefits of overriding Unity's lit shader: no extra code is needed for transparency because the shader already contains this functionality.

The bubble effect is the same thin-film shader in transparent mode, with the film thickness driven by procedural value noise that slowly scrolls vertically over time instead of a constant value. A gradient makes the film thicker toward the bottom. This mimics a real soap bubble, where gravity slowly drains the film downward, so its thickness (and therefore its color) keeps shifting. Turn it on with the **Bubble Depth** toggle in M1's `TFI_Math.hlsl`; the code is in `BubbleDepth.hlsl`. 

With the toggle on, `TFI_Math` calculates the film depth procedurally from value noise instead of sampling the usual `_FilmDepthMap` texture. The noise value ranges from 0-1, and the gradient is added to it (from 1 at the bottom to 0 at the top), so their sum ranges from 0-2. That sum is multiplied by the _FilmDepth parameter to get the film depth at any given point. Since the noise and gradient each average about 0.5, the _FilmDepth parameter represents roughly the average depth (with a maximum of twice that value) rather than a constant, uniform depth when the shader is in bubble depth mode.

## Porting to other Unity versions and engines

M2 is tied to URP 17.3, but M1 isn't tied to anything. `TFI_Fresnel(theta0, uv)` returns RGB reflectance for any surface, so any renderer with a Fresnel term can use it. Porting comes down to four steps:

1. **Bring over the math.** Copy `TFI_Math.hlsl` (and `BubbleDepth.hlsl` if you want the bubble effect, or turn the Bubble Depth toggle off). Expose the properties it reads, meaning the refractive indices, `_FilmDepth` and `_FilmDepthMap`, as material parameters in your engine. For a GLSL-based engine, the translation is mostly mechanical: `float3` becomes `vec3`, `saturate(x)` becomes `clamp(x, 0.0, 1.0)`, and so on.
2. **Find the Fresnel term.** In most PBR shaders this is a Schlick approximation that blends `F0` toward white, usually in a function named something like `F_Schlick`, `FresnelTerm` or `FresnelLerp`. Replace the whole Fresnel expression, not just its blend weight. URP's environment `lerp` (Part 2) showed why the weight alone isn't enough.
3. **Feed it the right angle.** θ₀ depends on which lighting term you are in:

   | Lighting term | θ₀ | Why |
   |---|---|---|
   | Direct specular, microfacet BRDF (Cook-Torrance, GGX) | `acos(saturate(dot(V, H)))` | The half vector `H` is the microfacet normal that reflects light toward the viewer |
   | Environment / image-based specular | `acos(saturate(dot(N, V)))` | No single light direction exists, so the view angle to the surface normal is used |
   | Simple non-microfacet models (perfect mirror, basic Phong) | `acos(saturate(dot(N, V)))` | The surface normal is the only normal available |

4. **Get the UV there.** The film thickness map needs the surface UV wherever the Fresnel term is evaluated. Many engines don't pass UVs that deep into the lighting code, which is exactly what M2's "propagation" files fix. If you only need a constant thickness, pass any value and skip this step.

```hlsl
// Before: typical Schlick Fresnel in a microfacet BRDF
float3 F = F0 + (1.0 - F0) * pow(1.0 - VoH, 5.0);

// After: thin-film Fresnel
float3 F = TFI_Fresnel(acos(saturate(VoH)), uv);
```

**Other Unity versions:** copy that version's `Lit.shader` include tree and make the same edits described in Part 2. The function names (`LightingPhysicallyBased`, `EnvironmentBRDFSpecular`, `GlobalIllumination`) have stayed fairly stable across URP versions, but the line numbers and signatures will differ. In the Built-in Render Pipeline, the equivalent spots are `FresnelTerm` and `FresnelLerp` in `UnityStandardBRDF.cginc`. HDRP already ships a built-in iridescence option based on the Belcour & Barla model (see References).

## Assumptions and limitations

> **Only three wavelengths are sampled.** This is the limitation with the biggest visual impact. The color is an approximation, and the most noticeable artifact is colorful banding as film thickness increases.
>
> ![Desmos graph showing the reflectance curve oscillating faster as film thickness increases](images/desmos-thickness.gif)
>
> As the graph shows, the reflectance curve oscillates faster as the film gets thicker. In reality, this makes the color fade to grey, because the total reflectance for each color evens out. With only three sample points along the curve, the calculated color instead shifts rapidly. A more robust solution could sample more wavelengths, or average the area under the curve for each color.

**Other assumptions and limitations:**
- **Unpolarized light.** The s- and p-polarized results are averaged equally, a standard assumption in computer graphics.
- **Simplified physics.** No absorption in the film (to avoid dealing with complex refractive indices), a constant IOR for all wavelengths (no dispersion), a single film layer, and a smooth film that follows the surface exactly.
- **Energy isn't strictly conserved.** The diffuse color doesn't dim when the film reflects more, and in transparent mode the transmitted light isn't tinted by the film.
- **Metallic and specular colors no longer tint reflections**, since the film replaces the specular color.
- **The outside IOR must be the smallest.** Otherwise total internal reflection can make the math return invalid values at steep angles.
- **Brighter rims on rough surfaces.** The environment path drops URP's roughness-based grazing term, so rough materials reflect more at the edges than stock Lit.
- **Forward and Forward+ only.** The Deferred path uses Unity's original GBuffer pass, so the effect won't appear there.


**Known Issues:**
- **(WIP) Not SRP Batcher compatible**, because the thin-film properties are declared outside the `UnityPerMaterial` buffer.

## References

- Bacterius, [Thin Film Interference for Computer Graphics](https://gamedev.net/tutorials/programming/graphics/thin-film-interference-for-computer-graphics-r2962), GameDev.net, 2013. The main source for this project's math and approach.
- [Thin-film math in Desmos](https://www.desmos.com/calculator/5wcoebnlgz)
- Unity Technologies, [URP source code](https://github.com/Unity-Technologies/Graphics/tree/6000.3/staging/Packages/com.unity.render-pipelines.universal) (`Lit.shader`, `Lighting.hlsl`, `BRDF.hlsl`, `GlobalIllumination.hlsl`), Unity 6000.3 / URP 17.3.0.
- Belcour & Barla, [A Practical Extension to Microfacet Theory for the Modeling of Varying Iridescence](https://belcour.github.io/blog/research/publication/2017/05/01/brdf-thin-film.html), ACM Transactions on Graphics (SIGGRAPH 2017). A more advanced model that addresses the three-wavelength limitation; used in Unity's HDRP.
- Wikipedia: [Thin-film interference](https://en.wikipedia.org/wiki/Thin-film_interference), [Fresnel equations](https://en.wikipedia.org/wiki/Fresnel_equations), [Snell's law](https://en.wikipedia.org/wiki/Snell%27s_law)

**Image credits:** soap bubble by [Karl Gaff](https://commons.wikimedia.org/wiki/File:Lipid_Islands_on_Soap_Bubble.jpg) ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)), diesel spill by [John](https://commons.wikimedia.org/wiki/File:Dieselrainbow.jpg) ([CC BY-SA 2.5](https://creativecommons.org/licenses/by-sa/2.5/)), bismuth crystal by [Dschwen](https://commons.wikimedia.org/wiki/File:Bismuth_crystal_macro.jpg) ([CC BY 2.5](https://creativecommons.org/licenses/by/2.5/)), all via Wikimedia Commons. Thin-film layer diagram by Bacterius, GameDev.net.

<sub><b>AI disclosure:</b> Parts of this README were written with AI assistance (Claude, by Anthropic).</sub>

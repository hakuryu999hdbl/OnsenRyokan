Shader "OnsenRyokan/Panoramic Skybox"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("Panorama (360°)", 2D) = "grey" {}
        _Tint ("Tint Color", Color) = (0.5, 0.5, 0.5, 0.5)
        [Gamma] _Exposure ("Exposure", Range(0, 8)) = 1
        _Rotation ("Rotation", Range(0, 360)) = 0
        _HorizonV ("Texture Horizon (bottom to top)", Range(0.25, 0.75)) = 0.5
        _SeamWidth ("Seam Blend Width (pixels per side)", Range(0, 32)) = 8
    }

    SubShader
    {
        Tags { "Queue"="Background" "RenderType"="Background" "PreviewType"="Skybox" }
        Cull Off ZWrite Off

        Pass
        {
            CGPROGRAM
            #pragma vertex Vert
            #pragma fragment Frag
            #pragma target 3.0
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            float4 _MainTex_TexelSize;
            half4 _MainTex_HDR;
            half4 _Tint;
            half _Exposure;
            float _Rotation;
            float _HorizonV;
            float _SeamWidth;

            struct Attributes
            {
                float4 vertex : POSITION;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct Varyings
            {
                float4 position : SV_POSITION;
                float3 direction : TEXCOORD0;
                UNITY_VERTEX_OUTPUT_STEREO
            };

            Varyings Vert(Attributes input)
            {
                Varyings output;
                UNITY_SETUP_INSTANCE_ID(input);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(output);
                float sine, cosine;
                sincos(radians(_Rotation), sine, cosine);
                float4 vertex = input.vertex;
                vertex.xz = mul(float2x2(cosine, -sine, sine, cosine), vertex.xz);
                output.position = UnityObjectToClipPos(vertex);
                output.direction = input.vertex.xyz;
                return output;
            }

            half4 Frag(Varyings input) : SV_Target
            {
                float3 direction = normalize(input.direction);
                float2 uv = float2(
                    0.5 - atan2(direction.z, direction.x) / (2.0 * UNITY_PI),
                    1.0 - acos(clamp(direction.y, -1.0, 1.0)) / UNITY_PI);

                // Align the texture horizon with eye level while keeping both poles fixed.
                uv.y += (_HorizonV - 0.5) * (4.0 * uv.y * (1.0 - uv.y));

                // A 0/1 longitude crossing is a small step on the sphere.
                float2 dx = ddx(uv);
                float2 dy = ddy(uv);
                dx.x -= round(dx.x);
                dy.x -= round(dy.x);
                half3 color = DecodeHDR(tex2Dgrad(_MainTex, uv, dx, dy), _MainTex_HDR);

                // Fade the two source edges together only near the join.
                float distanceToSeam = min(uv.x, 1.0 - uv.x);
                float blendWidth = _SeamWidth * _MainTex_TexelSize.x;
                if (distanceToSeam < blendWidth)
                {
                    float2 oppositeEdge = float2(1.0 - uv.x, uv.y);
                    half3 oppositeColor = DecodeHDR(
                        tex2Dgrad(_MainTex, oppositeEdge, float2(-dx.x, dx.y), float2(-dy.x, dy.y)),
                        _MainTex_HDR);
                    color = lerp(color, oppositeColor, 0.5 * (1.0 - smoothstep(0.0, blendWidth, distanceToSeam)));
                }

                return half4(color * _Tint.rgb * unity_ColorSpaceDouble.rgb * _Exposure, 1.0);
            }
            ENDCG
        }
    }

    Fallback Off
}

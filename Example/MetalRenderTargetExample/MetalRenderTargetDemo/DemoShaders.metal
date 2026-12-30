#include <metal_stdlib>
using namespace metal;

struct DemoVertex {
    float4 position; // xyz = local position, w = 1
    float4 normal;   // xyz = local normal, w = 0
    float4 uvAndPad; // xy = uv
};

struct DemoCameraUniforms {
    float4x4 projections[2];
    float4x4 viewMatrices[2];
    float4 satelliteCenters[2];
    float4x4 satelliteWorldFromModels[2];
    float4x4 satelliteModelsFromWorld[2];
    float time;
    float tintAlpha;
    float rateMapGridAlpha;
    float highlightIntensity;
};

struct DemoInstanceUniforms {
    float4x4 worldFromModel;
    float4 baseColor;
    float4 accentColor;
    int style; // 0: crystal, 1: torus, 2: satellite, 3: world grid ring, 99: billboard overlay
    int pad0;
    int pad1;
    int pad2;
};

struct DemoVertexOut {
    float4 position [[position]];
    uint viewID [[render_target_array_index]];
    float3 worldPos;
    float3 worldNormal;
    float3 cameraPos;
    float2 uv;
    float4 baseColor;
    float4 accentColor;
    int style [[flat]];
};

[[vertex]] DemoVertexOut demoVertex(
    uint vertexID [[vertex_id]],
    uint instanceID [[instance_id]],
    const device DemoVertex *vertices [[buffer(0)]],
    constant DemoCameraUniforms &camera [[buffer(1)]],
    constant DemoInstanceUniforms &instance [[buffer(2)]]
) {
    uint viewID = instanceID;
    DemoVertexOut out;
    out.viewID = viewID;
    out.baseColor = instance.baseColor;
    out.accentColor = instance.accentColor;
    out.style = instance.style;

    float4x4 viewMat = camera.viewMatrices[viewID];
    out.cameraPos = float3(
        -dot(viewMat[0].xyz, viewMat[3].xyz),
        -dot(viewMat[1].xyz, viewMat[3].xyz),
        -dot(viewMat[2].xyz, viewMat[3].xyz)
    );

    if (instance.style == 99) {
        // Full-screen billboard overlay quad (Reverse-Z far background)
        float2 positions[6] = {
            float2(-1.0, -1.0), float2( 1.0, -1.0), float2(-1.0,  1.0),
            float2(-1.0,  1.0), float2( 1.0, -1.0), float2( 1.0,  1.0)
        };
        float2 p = positions[vertexID % 6];
        out.position = float4(p, 0.0001, 1.0);
        out.worldPos = float3(p, 0.0);
        out.worldNormal = float3(0.0, 0.0, 1.0);
        out.uv = p * 0.5 + 0.5;
        return out;
    }

    DemoVertex v = vertices[vertexID];
    float4 worldPos4 = instance.worldFromModel * float4(v.position.xyz, 1.0);
    float3x3 normalMatrix = float3x3(
        instance.worldFromModel[0].xyz,
        instance.worldFromModel[1].xyz,
        instance.worldFromModel[2].xyz
    );
    float3 worldNormal = normalize(normalMatrix * v.normal.xyz);

    out.position = camera.projections[viewID] * viewMat * worldPos4;
    out.worldPos = worldPos4.xyz;
    out.worldNormal = worldNormal;
    out.uv = v.uvAndPad.xy;
    return out;
}

float softBoxLight(float2 uv, float2 center, float2 halfSize) {
    float2 edge = abs(uv - center) - halfSize;
    float distanceToBox = length(max(edge, 0.0)) + min(max(edge.x, edge.y), 0.0);
    return 1.0 - smoothstep(-0.008, 0.018, distanceToBox);
}

float3 sampleStudioEnvironment(float3 ray, float time) {
    float3 direction = normalize(ray);
    float2 uv = float2(
        atan2(direction.z, direction.x) * 0.15915494 + 0.5,
        asin(clamp(direction.y, -1.0, 1.0)) * 0.31830989 + 0.5
    );

    float skyBlend = smoothstep(0.28, 0.82, uv.y);
    float3 color = mix(float3(0.012, 0.025, 0.055), float3(0.12, 0.25, 0.38), skyBlend);
    float floorBlend = 1.0 - smoothstep(0.46, 0.54, uv.y);
    color = mix(color, float3(0.025, 0.045, 0.065), floorBlend);

    float panelA = softBoxLight(uv, float2(0.24 + sin(time * 0.18) * 0.015, 0.60), float2(0.045, 0.23));
    float panelB = softBoxLight(uv, float2(0.70, 0.55 + cos(time * 0.14) * 0.012), float2(0.032, 0.18));
    float horizonLine = 1.0 - smoothstep(0.008, 0.028, abs(uv.y - (0.43 + sin(uv.x * 18.0 + time * 0.3) * 0.018)));

    color += panelA * float3(2.4, 2.9, 3.4);
    color += panelB * float3(3.2, 1.45, 0.65);
    color += horizonLine * float3(0.04, 0.48, 0.72);
    return color;
}

float rayTriangle(
    float3 origin,
    float3 ray,
    float3 a,
    float3 b,
    float3 c,
    thread float3 &normal
) {
    float3 edge1 = b - a;
    float3 edge2 = c - a;
    float3 p = cross(ray, edge2);
    float determinant = dot(edge1, p);
    if (abs(determinant) < 0.000001) {
        return -1.0;
    }

    float inverseDeterminant = 1.0 / determinant;
    float3 fromA = origin - a;
    float u = dot(fromA, p) * inverseDeterminant;
    if (u < 0.0 || u > 1.0) {
        return -1.0;
    }

    float3 q = cross(fromA, edge1);
    float v = dot(ray, q) * inverseDeterminant;
    if (v < 0.0 || u + v > 1.0) {
        return -1.0;
    }

    float distance = dot(edge2, q) * inverseDeterminant;
    if (distance <= 0.002) {
        return -1.0;
    }

    normal = normalize(cross(edge1, edge2));
    return distance;
}

float4 traceOrbitingCrystal(float3 origin, float3 ray, constant DemoCameraUniforms &camera, float time) {
    float closestDistance = 1.0e6;
    int hitIndex = -1;
    float3 hitNormal = float3(0.0);

    for (uint i = 0; i < 2; ++i) {
        if (camera.satelliteCenters[i].w < 0.5) {
            continue;
        }

        float4x4 modelFromWorld = camera.satelliteModelsFromWorld[i];
        float3 localOrigin = (modelFromWorld * float4(origin, 1.0)).xyz;
        float3 localRay = normalize((modelFromWorld * float4(ray, 0.0)).xyz);

        // Reject rays outside a small bounding sphere before testing the crystal's 12 triangular faces.
        float3 originToCenter = localOrigin;
        float halfB = dot(originToCenter, localRay);
        float boundRadius = 0.105;
        float discriminant = halfB * halfB - (dot(originToCenter, originToCenter) - boundRadius * boundRadius);
        if (discriminant < 0.0) {
            continue;
        }

        float localClosest = 1.0e6;
        float3 localHitNormal = float3(0.0);
        float3 top = float3(0.0, 0.07975, 0.0);
        float3 bottom = float3(0.0, -0.07975, 0.0);
        for (uint face = 0; face < 6; ++face) {
            float angleA = float(face) * (2.0 * M_PI_F / 6.0);
            float angleB = float(face + 1) * (2.0 * M_PI_F / 6.0);
            float3 a = float3(cos(angleA) * 0.055, 0.0, sin(angleA) * 0.055);
            float3 b = float3(cos(angleB) * 0.055, 0.0, sin(angleB) * 0.055);
            float3 faceNormal;
            float topDistance = rayTriangle(localOrigin, localRay, top, b, a, faceNormal);
            if (topDistance > 0.0 && topDistance < localClosest) {
                localClosest = topDistance;
                localHitNormal = faceNormal;
            }
            float bottomDistance = rayTriangle(localOrigin, localRay, bottom, a, b, faceNormal);
            if (bottomDistance > 0.0 && bottomDistance < localClosest) {
                localClosest = bottomDistance;
                localHitNormal = faceNormal;
            }
        }

        if (localClosest < 1.0e6) {
            float3 localHit = localOrigin + localRay * localClosest;
            float3 worldHit = (camera.satelliteWorldFromModels[i] * float4(localHit, 1.0)).xyz;
            float worldDistance = length(worldHit - origin);
            if (worldDistance < closestDistance) {
                closestDistance = worldDistance;
                hitIndex = int(i);
                hitNormal = normalize((camera.satelliteWorldFromModels[i] * float4(localHitNormal, 0.0)).xyz);
            }
        }
    }

    if (hitIndex < 0) {
        return float4(0.0);
    }

    float3 lightDirection = normalize(float3(0.45, 0.82, 0.55));
    float diffuse = 0.22 + max(dot(hitNormal, lightDirection), 0.0) * 0.9;
    float3 baseColor = hitIndex == 0 ? float3(1.0, 0.30, 0.07) : float3(0.05, 0.82, 0.48);
    float3 reflection = sampleStudioEnvironment(reflect(-ray, hitNormal), time);
    float3 color = baseColor * diffuse + reflection * pow(1.0 - abs(dot(hitNormal, -ray)), 4.0) * 0.8;
    return float4(color, 1.0);
}

[[fragment]] half4 demoFragment(
    DemoVertexOut in [[stage_in]],
    constant DemoCameraUniforms &camera [[buffer(1)]]
) {
    if (in.style == 99) {
        float2 uv = in.uv;
        half4 result = half4(0.0);

        // Subtle translucent cyan tint for demonstrating the billboard plane
        if (camera.tintAlpha > 0.001) {
            float edgeX = min(uv.x, 1.0 - uv.x);
            float edgeY = min(uv.y, 1.0 - uv.y);
            float borderGlow = smoothstep(0.04, 0.0, min(edgeX, edgeY));
            float3 tint = mix(float3(0.08, 0.45, 0.72), float3(0.25, 0.90, 1.0), borderGlow);
            float alpha = camera.tintAlpha + borderGlow * camera.tintAlpha * 1.6;
            result = half4(half3(tint * alpha), half(alpha));
        }

        // Optional RateMap / UV density grid visualization for Step 6
        if (camera.rateMapGridAlpha > 0.001) {
            float2 centered = (uv - 0.5) * 2.0;
            float r = length(centered);
            float2 gridUV = uv * 12.0;
            float2 f = abs(fract(gridUV - 0.5) - 0.5) / fwidth(gridUV);
            float line = 1.0 - min(min(f.x, f.y), 1.0);
            float foveaRing = smoothstep(0.03, 0.0, abs(r - 0.55));
            float3 gridColor = mix(float3(0.2, 0.9, 1.0), float3(1.0, 0.75, 0.25), smoothstep(0.35, 0.95, r));
            float gridAlpha = (line * 0.28 + foveaRing * 0.55) * camera.rateMapGridAlpha;
            result = max(result, half4(half3(gridColor * gridAlpha), half(gridAlpha)));
        }

        return result;
    }

    if (in.style == 3) {
        // World-space floor reference ring/grid
        float2 p = in.uv * 2.0 - 1.0;
        float dist = length(p);
        float ring1 = smoothstep(0.035, 0.0, abs(dist - 0.88));
        float ring2 = smoothstep(0.025, 0.0, abs(dist - 0.52));
        float angle = atan2(p.y, p.x);
        float sweep = 0.5 + 0.5 * sin(angle * 6.0 - camera.time * 2.5);
        float alpha = (ring1 * (0.45 + 0.45 * sweep) + ring2 * 0.35) * in.baseColor.a;
        if (alpha < 0.01) {
            discard_fragment();
        }
        float3 col = mix(in.baseColor.rgb, in.accentColor.rgb, sweep);
        return half4(half3(col * alpha), half(alpha));
    }

    float3 N = normalize(in.worldNormal);
    float3 V = normalize(in.cameraPos - in.worldPos);

    if (in.style == 0 || in.style == 1) {
        // Approximate thick glass by tracing reflected and refracted rays into a procedural studio environment.
        float3 surfaceNormal = dot(N, V) >= 0.0 ? N : -N;
        float3 incident = -V;
        float ior = in.style == 0 ? 1.48 : 1.40;

        float3 refractedRed = refract(incident, surfaceNormal, 1.0 / (ior - 0.045));
        float3 refractedGreen = refract(incident, surfaceNormal, 1.0 / ior);
        float3 refractedBlue = refract(incident, surfaceNormal, 1.0 / (ior + 0.055));
        float3 reflectedRay = reflect(incident, surfaceNormal);

        if (dot(refractedRed, refractedRed) < 0.0001) refractedRed = reflectedRay;
        if (dot(refractedGreen, refractedGreen) < 0.0001) refractedGreen = reflectedRay;
        if (dot(refractedBlue, refractedBlue) < 0.0001) refractedBlue = reflectedRay;

        float3 redSample = sampleStudioEnvironment(refractedRed, camera.time);
        float3 greenSample = sampleStudioEnvironment(refractedGreen, camera.time);
        float3 blueSample = sampleStudioEnvironment(refractedBlue, camera.time);
        float4 crystalHit = traceOrbitingCrystal(in.worldPos, refractedGreen, camera, camera.time);
        float3 transmission = float3(redSample.r, greenSample.g, blueSample.b);
        transmission = mix(transmission, crystalHit.rgb, crystalHit.a);
        float3 reflection = sampleStudioEnvironment(reflectedRay, camera.time);

        float facing = clamp(dot(surfaceNormal, V), 0.0, 1.0);
        float f0 = ((ior - 1.0) / (ior + 1.0)) * ((ior - 1.0) / (ior + 1.0));
        float fresnel = f0 + (1.0 - f0) * pow(1.0 - facing, 5.0);
        float3 tint = mix(float3(1.0), in.baseColor.rgb, 0.28);
        transmission *= tint;
        float3 color = mix(transmission, reflection, fresnel);
        color += in.accentColor.rgb * pow(1.0 - facing, 3.0) * 0.12;
        if (in.style == 1) {
            float interference = 0.5 + 0.5 * sin(in.uv.x * 50.0 + in.uv.y * 18.0 - camera.time * 1.5);
            color += in.accentColor.rgb * interference * 0.045;
        }

        color *= (1.0 + camera.highlightIntensity * 0.25);
        float alpha = in.style == 0 ? 0.88 : 0.84;
        return half4(half3(color), half(alpha));
    }

    if (in.style == 4 || in.style == 5) {
        float3 lightDirection = normalize(float3(0.42, 0.82, 0.36));
        float diffuse = 0.3 + max(dot(N, lightDirection), 0.0) * 0.7;
        float rim = pow(1.0 - abs(dot(N, V)), 2.4);
        float pulse = 0.86 + 0.14 * sin(camera.time * 4.2 + in.worldPos.y * 18.0);
        float3 halfVector = normalize(lightDirection + V);
        float specular = pow(max(dot(N, halfVector), 0.0), 48.0);
        float3 color = in.baseColor.rgb * diffuse;
        color += in.accentColor.rgb * (1.25 + rim * 2.4 + specular * 1.8) * pulse;
        return half4(half3(color), 1.0);
    }

    float3 lightDir1 = normalize(float3(0.55, 0.85, 0.65));
    float3 lightDir2 = normalize(float3(-0.7, -0.2, 0.5));
    float diff1 = max(dot(N, lightDir1), 0.0);
    float diff2 = max(dot(N, lightDir2), 0.0);
    float3 H = normalize(lightDir1 + V);
    float spec = pow(max(dot(N, H), 0.0), 32.0);
    float fresnel = pow(1.0 - max(dot(N, V), 0.0), 2.5);
    float3 color = in.baseColor.rgb * (0.28 + diff1 * 0.72 + diff2 * 0.22);
    color += in.accentColor.rgb * (fresnel * 0.75 + spec * 0.55);
    color *= (1.0 + camera.highlightIntensity * 0.25);
    return half4(half3(color), half(in.baseColor.a));
}

struct DemoPostProcessingUniforms {
    float4 amounts; // bloom, blur, pixelate, edges
    float pixelBlockSize;
    float padding0;
    float padding1;
    float padding2;
};

float4 postSample(texture2d_array<half, access::read> source, int2 position, uint slice) {
    int2 maximum = int2(source.get_width() - 1, source.get_height() - 1);
    uint2 clampedPosition = uint2(clamp(position, int2(0), maximum));
    return float4(source.read(clampedPosition, slice));
}

float postLuminance(float3 color) {
    return dot(color, float3(0.2126, 0.7152, 0.0722));
}

[[kernel]] void demoPostProcess(
    texture2d_array<half, access::read> source [[texture(0)]],
    texture2d_array<half, access::write> destination [[texture(1)]],
    constant DemoPostProcessingUniforms &uniforms [[buffer(0)]],
    uint3 gid [[thread_position_in_grid]]
) {
    if (gid.x >= destination.get_width() ||
        gid.y >= destination.get_height() ||
        gid.z >= destination.get_array_size()) {
        return;
    }

    int2 p = int2(gid.xy);
    float4 center = postSample(source, p, gid.z);
    float4 result = center;

    if (uniforms.amounts.x > 0.001) {
        float4 glow = float4(0.0);
        float weightSum = 0.0;
        for (int y = -3; y <= 3; ++y) {
            for (int x = -3; x <= 3; ++x) {
                float2 offset = float2(x, y);
                float weight = exp(-dot(offset, offset) / 5.0);
                float4 sampleColor = postSample(source, p + int2(x, y) * 10, gid.z);
                float brightness = max(postLuminance(sampleColor.rgb) - 0.48, 0.0);
                float contribution = brightness / max(postLuminance(sampleColor.rgb), 0.001);
                glow.rgb += sampleColor.rgb * contribution * weight;
                glow.a += sampleColor.a * contribution * weight;
                weightSum += weight;
            }
        }
        glow /= max(weightSum, 0.001);
        float amount = saturate(uniforms.amounts.x);
        result.rgb = center.rgb + glow.rgb * amount * 6.0;
        result.a = saturate(center.a + glow.a * amount * 2.4);
    }

    if (uniforms.amounts.y > 0.001) {
        float4 blurred = float4(0.0);
        float weightSum = 0.0;
        for (int y = -3; y <= 3; ++y) {
            for (int x = -3; x <= 3; ++x) {
                float2 offset = float2(x, y);
                float weight = exp(-dot(offset, offset) / 4.5);
                blurred += postSample(source, p + int2(x, y) * 8, gid.z) * weight;
                weightSum += weight;
            }
        }
        blurred /= max(weightSum, 0.001);
        result = mix(result, blurred, saturate(uniforms.amounts.y));
    }

    if (uniforms.amounts.z > 0.001) {
        int blockSize = max(1, int(round(uniforms.pixelBlockSize)));
        int2 blockCenter = (p / blockSize) * blockSize + int2(blockSize / 2);
        float4 pixelated = postSample(source, blockCenter, gid.z);
        result = mix(result, pixelated, saturate(uniforms.amounts.z));
    }

    if (uniforms.amounts.w > 0.001) {
        float tl = postLuminance(postSample(source, p + int2(-1, -1), gid.z).rgb);
        float tc = postLuminance(postSample(source, p + int2( 0, -1), gid.z).rgb);
        float tr = postLuminance(postSample(source, p + int2( 1, -1), gid.z).rgb);
        float ml = postLuminance(postSample(source, p + int2(-1,  0), gid.z).rgb);
        float mr = postLuminance(postSample(source, p + int2( 1,  0), gid.z).rgb);
        float bl = postLuminance(postSample(source, p + int2(-1,  1), gid.z).rgb);
        float bc = postLuminance(postSample(source, p + int2( 0,  1), gid.z).rgb);
        float br = postLuminance(postSample(source, p + int2( 1,  1), gid.z).rgb);
        float gx = -tl - 2.0 * ml - bl + tr + 2.0 * mr + br;
        float gy = -tl - 2.0 * tc - tr + bl + 2.0 * bc + br;
        float edge = smoothstep(0.16, 0.52, length(float2(gx, gy)));
        float3 edgeColor = mix(float3(0.006, 0.012, 0.025), float3(0.16, 0.9, 1.0), edge);
        float edgeAmount = saturate(uniforms.amounts.w);
        result.rgb = mix(result.rgb, edgeColor * edge, edgeAmount);
        result.a = max(result.a, edge * edgeAmount);
    }

    destination.write(half4(half3(result.rgb), half(result.a)), gid.xy, gid.z);
}

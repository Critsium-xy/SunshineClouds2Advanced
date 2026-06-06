#[compute]
#version 450

// Render-resolution spatial denoise.
// Split out of the post pass so it runs ONCE per render texel instead of once per full-res
// pixel (at Quarter that is ~16x less work, at Half ~4x). Reads the temporally-resolved cloud
// colour, applies an edge-aware (luminance + density) bilateral that smooths the residual grain
// in thin wisps and along the light/dark terminator while keeping the terminator and the cloud
// silhouette sharp, then writes the denoised render-resolution colour for the post pass to
// upscale + composite.

#include "./CloudsInc.comp"

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(binding = 0) uniform sampler2D resolved_color_image;        // TAA output (render res)
layout(rgba16f, binding = 1) uniform image2D denoised_color_image; // -> post pass (reuses raw_color)

layout(binding = 2) uniform uniformBuffer {
	GenericData data;
} genericData;

void main() {
	ivec2 uv = ivec2(gl_GlobalInvocationID.xy);
	ivec2 size = ivec2(genericData.data.raster_size);

	if (uv.x >= size.x || uv.y >= size.y) {
		return;
	}

	vec4 center = texelFetch(resolved_color_image, uv, 0);

	float blurPower = genericData.data.blurPower;
	if (blurPower <= 0.0) {
		imageStore(denoised_color_image, uv, center);
		return;
	}

	// blurQuality picks the kernel radius (1 -> 3x3, 2 -> 5x5, 3 -> 7x7).
	int radius = clamp(int(genericData.data.blurQuality), 1, 3);

	float centerLuma = dot(center.rgb, vec3(0.299, 0.587, 0.114));
	float centerDensity = center.a;

	vec4 sum = center;
	float wsum = 1.0;
	for (int sy = -radius; sy <= radius; sy++) {
		for (int sx = -radius; sx <= radius; sx++) {
			if (sx == 0 && sy == 0) { continue; }
			ivec2 nuv = clamp(uv + ivec2(sx, sy), ivec2(0), size - ivec2(1));
			vec4 s = texelFetch(resolved_color_image, nuv, 0);
			float sLuma = dot(s.rgb, vec3(0.299, 0.587, 0.114));
			float spatialW = 1.0 / (1.0 + float(sx * sx + sy * sy));
			// relative luma weight (exposure independent) preserves the terminator;
			// weak density weight lets the cloud/sky silhouette FEATHER (soft edges) instead of
			// staying crisp - decoupled from clouds_sharpness so it costs no extra march steps.
			float lumaW = exp(-abs(sLuma - centerLuma) / (centerLuma * 0.5 + 0.05));
			float densW = exp(-abs(s.a - centerDensity) * 1.0);
			float w = spatialW * lumaW * densW;
			sum += s * w;
			wsum += w;
		}
	}

	vec4 filtered = sum / wsum;
	// blurPower scales how strongly the filter is applied (0 = off, >=1 = full).
	imageStore(denoised_color_image, uv, mix(center, filtered, clamp(blurPower, 0.0, 1.0)));
}

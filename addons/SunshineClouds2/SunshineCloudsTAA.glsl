#[compute]
#version 450

// Temporal resolve pass for the 2-pass cloud denoiser.
// Pass 1 (SunshineCloudsCompute) now writes only the RAW single-sample cloud colour/data.
// This pass reads that raw result WITH a spatial neighbourhood, reprojects the history,
// clamps the history into the current frame's 3x3 colour AABB (neighbourhood clamping),
// then blends. The clamp lets a high accumulation_decay clean the dither noise in stable
// regions while preventing the stale history from smearing where content actually changed.

#include "./CloudsInc.comp"

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(binding = 0) uniform sampler2D raw_color_image;             // pass 1 raw colour (this frame)
layout(binding = 1) uniform sampler2D raw_data_image;              // pass 1 raw data (init/traveled/finalDensity/depthBreak)

// Ping-pong history bindings (swapped per frame via two uniform sets in SunshineClouds.gd):
// Reading history colour via sampler2D (linear_sampler_no_repeat) gives smooth sub-pixel bilinear
// reprojection under slow camera motion instead of integer texel snapping, while history data uses
// nearest_sampler so distance and depthBreak flags never smear across depth discontinuities.
layout(binding = 2) uniform sampler2D hist_color_image;            // previous frame resolved colour (linear)
layout(rgba16f, binding = 3) uniform image2D out_hist_color_image; // next frame colour history
layout(binding = 4) uniform sampler2D hist_data_image;             // previous frame resolved data (nearest)
layout(rgba32f, binding = 5) uniform image2D out_hist_data_image;  // next frame data history

layout(rgba16f, binding = 6) uniform image2D resolved_color_image; // -> denoise / post pass
layout(rgba32f, binding = 7) uniform image2D resolved_data_image;  // -> post pass

layout(binding = 8) uniform uniformBuffer {
	GenericData data;
} genericData;

layout(binding = 9, std140) uniform SceneDataBlock {
	SceneData data;
	SceneData prev_data;
} scene_data_block;

// Luma-weighted reversible tonemap (Karis "tonemap for TAA"): compresses unbounded HDR into [0,1) so the
// neighbourhood clamp + temporal blend below run in a bounded range. This is what actually removes the
// HDR fireflies/sparkle (e.g. bright backlit rims near the sun) that a plain HDR clamp/blend leaves,
// because there the neighbourhood range is enormous and the clamp barely constrains the noisy history.
vec3 taaTonemap(vec3 c)   { return c / (1.0 + dot(c, vec3(0.2126, 0.7152, 0.0722))); }
vec3 taaUntonemap(vec3 c) { return c / max(1.0 - dot(c, vec3(0.2126, 0.7152, 0.0722)), 1e-4); }


void main() {
	ivec2 uv = ivec2(gl_GlobalInvocationID.xy);
	ivec2 size = ivec2(genericData.data.raster_size);

	if (uv.x >= size.x || uv.y >= size.y) {
		return;
	}

	vec2 depthUV = (vec2(uv) + 0.5) / vec2(size);

	// Current raw sample + its data.
	vec4 raw = texelFetch(raw_color_image, uv, 0);
	vec4 rawData = texelFetch(raw_data_image, uv, 0);
	float initialdistanceSample = rawData.r;
	float traveledDistance = rawData.g;
	float finalDensityDistance = rawData.b;
	float currentDepthBreak = rawData.a;

	// --- Spatial neighbourhood AABB of the CURRENT frame (3x3). ---
	// In noisy-but-static regions neighbours also carry noise, so the AABB is wide and the
	// clean history survives the clamp (=> temporal smoothing). Where content changed the
	// AABB no longer contains the stale history, so it gets pulled in (=> no ghosting).
	// Colour AABB is built in TONEMAPPED space (bounded [0,1)); alpha stays linear.
	vec3 raw_tm = taaTonemap(raw.rgb);
	vec3 nmin_tm = raw_tm;
	vec3 nmax_tm = raw_tm;
	float amin = raw.a;
	float amax = raw.a;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			ivec2 nuv = clamp(uv + ivec2(x, y), ivec2(0), size - ivec2(1));
			vec4 s = texelFetch(raw_color_image, nuv, 0);
			vec3 s_tm = taaTonemap(s.rgb);
			nmin_tm = min(nmin_tm, s_tm);
			nmax_tm = max(nmax_tm, s_tm);
			amin = min(amin, s.a);
			amax = max(amax, s.a);
		}
	}

	// --- Reproject this pixel's world hit point into the previous frame (camera motion). ---
	vec2 ndc = depthUV * 2.0 - 1.0;
	vec4 viewPos = scene_data_block.data.inv_projection_matrix * vec4(ndc, 0.0, 1.0);
	viewPos.xyz /= viewPos.w;
	vec3 raydirection = normalize(mat3(scene_data_block.data.main_cam_inv_view_matrix) * normalize(viewPos.xyz));
	vec3 rayOrigin = scene_data_block.data.main_cam_inv_view_matrix[3].xyz;

	float maxstep = genericData.data.max_step_distance;
	float accumdecay = genericData.data.accumilation_decay;

	// Anchor reprojection on where the cloud actually IS (finalDensityDistance), not total march
	// length (traveledDistance). For thin clouds over empty sky, traveledDistance runs to the full
	// step budget, producing wrong motion vectors and smearing under camera rotation.
	vec3 worldFinalPos = rayOrigin + raydirection * max(finalDensityDistance, 0.001);
	vec3 delta = rayOrigin - scene_data_block.prev_data.main_cam_inv_view_matrix[3].xyz;
	worldFinalPos += delta;

	bool ovr = false;
	vec4 reprojectedScreenPos = vec4(0.0);
	#if ((GODOT_VERSION_MAJOR == 4) && (GODOT_VERSION_MINOR == 4)) || ((GODOT_VERSION_MAJOR == 4) && (GODOT_VERSION_MINOR == 5))
		vec4 reprojectedClipPos = scene_data_block.prev_data.view_matrix * vec4(worldFinalPos, 1.0);
		reprojectedClipPos.z -= 0.01;
		if (reprojectedClipPos.z > 0.0) { ovr = true; }
		reprojectedScreenPos = scene_data_block.prev_data.projection_matrix * reprojectedClipPos;
	#else
		mat4 view_matrix = transpose(mat4(
			scene_data_block.prev_data.view_matrix[0],
			scene_data_block.prev_data.view_matrix[1],
			scene_data_block.prev_data.view_matrix[2],
			vec4(0.0, 0.0, 0.0, 1.0)));
		vec4 reprojectedClipPos = view_matrix * vec4(worldFinalPos, 1.0);
		reprojectedClipPos.z -= 0.01;
		if (reprojectedClipPos.z > 0.0) { ovr = true; }
		reprojectedScreenPos = scene_data_block.prev_data.projection_matrix * reprojectedClipPos;
	#endif

	vec2 reproj_uv = (reprojectedScreenPos.xy / reprojectedScreenPos.w) * 0.5 + 0.5;
	bool offscreen = ovr || reprojectedScreenPos.w <= 0.0 ||
		any(lessThan(reproj_uv, vec2(0.0))) || any(greaterThan(reproj_uv, vec2(1.0)));

	float travelspeed = length(delta) + maxstep;

	vec4 resolvedColor;
	vec4 resolvedData;

	if (offscreen || accumdecay <= 0.0) {
		// Disocclusion / offscreen / first frame: rebuild from this frame.
		resolvedColor = raw;
		resolvedData = vec4(initialdistanceSample, traveledDistance, finalDensityDistance, currentDepthBreak);
	} else {
		// Sub-pixel bilinear fetch for history colour, nearest fetch for distance/depthBreak data.
		vec4 histColor = texture(hist_color_image, reproj_uv);
		vec4 histData  = texture(hist_data_image, reproj_uv);

		if (currentDepthBreak != histData.a && abs(initialdistanceSample - histData.r) > travelspeed * 0.5) {
			resolvedColor = raw;
			resolvedData = vec4(initialdistanceSample, traveledDistance, finalDensityDistance, currentDepthBreak);
		} else {
			// Neighbourhood clamp + temporal blend. Colour is done in TONEMAPPED space so bright backlit rims
			// near the sun can't leave HDR fireflies; alpha stays linear. Inverse-tonemap back to real HDR so the
			// bilateral/post passes are unaffected (converged, noise-free pixels are preserved exactly).
			vec3 hist_tm = taaTonemap(histColor.rgb);
			vec3 clampedHist_tm = clamp(hist_tm, nmin_tm, nmax_tm);
			vec3 resolved_tm = clampedHist_tm * accumdecay + raw_tm * (1.0 - accumdecay);
			resolvedColor.rgb = taaUntonemap(resolved_tm);
			float clampedHistA = clamp(histColor.a, amin, amax);
			resolvedColor.a = clampedHistA * accumdecay + raw.a * (1.0 - accumdecay);
			resolvedData.r = mix(histData.r, initialdistanceSample, 1.0 - accumdecay);
			resolvedData.g = mix(histData.g, traveledDistance, 1.0 - accumdecay);
			resolvedData.b = mix(histData.b, finalDensityDistance, 1.0 - accumdecay);
			resolvedData.a = currentDepthBreak;
		}
	}

	resolvedData.r = min(resolvedData.r, initialdistanceSample);

	// Write next-frame history (ping-pong) and the resolved output for the denoise/post pass.
	imageStore(out_hist_color_image, uv, resolvedColor);
	imageStore(out_hist_data_image, uv, resolvedData);

	imageStore(resolved_color_image, uv, resolvedColor);
	imageStore(resolved_data_image, uv, resolvedData);
}

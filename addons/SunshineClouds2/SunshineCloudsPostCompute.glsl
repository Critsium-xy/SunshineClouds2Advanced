#[compute]
#version 450

#include "./CloudsInc.comp"
#include "./SunshineCloudsPostCompute.comp"
// reimport nudge v2: Godot does not track #include changes, so this parent must be re-imported
// whenever SunshineCloudsPostCompute.comp is edited (otherwise it keeps stale compiled SPIR-V).

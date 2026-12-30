# SunshineClouds2Advanced

An optimized fork of [SunshineClouds2](https://github.com/Bonkahe/SunshineClouds2) by David House (Bonkahe).

SunshineClouds2 Addon has some problems:

1. Performance not good enough
2. Denoiser is bad
3. Cloud's edge are too hard
4. Hard to be used with custom skybox

This forked repo is meant to solve these problems.

<img width="796" height="466" alt="d330eb7765ef48df51c8286e3c6b48f3" src="https://github.com/user-attachments/assets/587d9093-0244-4ca7-8bb2-fdd073ccf928" />

---

These info below is the README.md of the original version ([Bonkahe/SunshineClouds2](https://github.com/Bonkahe/SunshineClouds2)):

<img src="https://github.com/Bonkahe/SunshineClouds2/blob/main/githubstuff/Logo.png?raw=true">

# SunshineClouds
## Videos:

Beginner tutorial: [https://www.youtube.com/watch?v=aEDDkGIfwDY](https://www.youtube.com/watch?v=aEDDkGIfwDY)

30 Minute DeepDive: [https://www.youtube.com/watch?v=hqhWR0CxZHA](https://www.youtube.com/watch?v=hqhWR0CxZHA)

## Updates:

2.2->2.7:
Too many improvements to list, but a couple that I could remmember was MSAA support, Godot fog compatability slider, view distance discarding allowing far clipping on cameras to be shorter without impacting cloud rendering, lots of performance increases within the compute shader itself, minor overhaul of said compute shader. (MSAA support and the overhaul to support it was done by the community member Lanata, thank you so much for the work you did!)

2.2: Lots of bug fixes, implemented more sampling functionality, as well as implementing support for Apple (Metal) and better AMD support, also improved performance and implemented automatic handling of version changes.

2.1: Mostly bug fixes following asset release on the asset library

2.0: Rebuilt from the ground up to use the compositor system, improving performance and visuals.

## Features
* Fully volumetric clouds, extendable as far from the camera as you want with the correct settings
* Easy Setup (besides getting the addon installed it comes down to like 3 clicks)
* Performant (I use resolution options with upscaling and depth handling, allow for soft clouds at low resolution you can still fly through)
* Soft visuals, or cartoony, styling options allows for a wide range of options
* Entirely procedural, or paint in clouds using the editor tools, able to paint in density as well as color to tint clouds differently depending on region

## Installation

1. Download either here or in the asset library by searching for "Sunshine Clouds 2"
2. Activate Plugin (Project->Project Settings->Plugins->SunshineClouds2)
3. Add a SunshineCloudsDriverGD node to your scene
4. Ensure your scene has a World Environment present in it
5. Press "Generate Clouds Resource" button in the driver
6. Add a directional light to the "Tracked Directional Lights" array on the driver
7. Have fun!

## Eye candy 
(Terrain not included, that comes later xD )
<img src="https://github.com/Bonkahe/SunshineClouds2/blob/main/githubstuff/PreviewGif_Environment.gif">
<img src="https://github.com/Bonkahe/SunshineClouds2/blob/main/githubstuff/PreviewGif_Tools.gif">
<img src="https://github.com/Bonkahe/SunshineClouds2/blob/main/githubstuff/ScreenShot1.png">
<img src="https://github.com/Bonkahe/SunshineClouds2/blob/main/githubstuff/ScreenShot2.png">

## Contribution
Feel free to make pr's or issues here, I will fix them as able, I will love to see whatever you all come up with!
For questions feel free to hit me up on discord: [https://discord.com/invite/zGMPmPJ2Y8](https://discord.com/invite/zGMPmPJ2Y8)
Thank you so much to all the wonderful people who support me.

### Current outstanding issues
* Need to implement screen space shadows
* When shadow cookies are available (A pr is currently live with someone working on this in the Godot repo, I will pursue this whenever they get it merged)


## License & Attribution
This project is released under the [MIT License](./LICENSE).

* Original plugin: [SunshineClouds2](https://github.com/Bonkahe/SunshineClouds2) — Copyright (c) 2025 David House (Bonkahe), licensed under the MIT License.
* Optimizations & modifications: Copyright (c) 2026 Critsium-xy, licensed under the MIT License.
* Editor dock SVG icons (`addons/SunshineClouds2/Dock/Icons/`): [Font Awesome Free 6.7.2](https://fontawesome.com/license/free) by Fonticons, Inc., licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).

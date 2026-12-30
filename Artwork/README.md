# Practice models

The app loads one transmitter at a time. Each model has its own triangle mesh, one moving button group, eight lighting samples along the orbit and two full-resolution views at rest and under pressure. The Metal renderer interpolates the camera and projects the lighting onto the moving surface. With Reduce Motion enabled the camera and key stay still and the pressed surface changes colour. Idle views draw on demand.

These are original product illustrations for identifying a control, with adjusted scale and materials for a small viewport. They are not engineering drawings or proof of protocol compatibility. DJI owns its marks. The project is independent of DJI.

- [Studio.py](Studio.py) contains shared construction, materials and lights. [Transmitter.py](Transmitter.py) is the original Mini and Finder artwork scene. The first-generation Practice assets remain directly under [Resources/Practice](../Resources/Practice).
- [MiniSeries.py](MiniSeries.py), [ClassicSeries.py](ClassicSeries.py) and [MicThree.py](MicThree.py) build the five additional bodies. Reference the [Mini family comparison](../Docs/HardwareFamily.md), [DJI Mic](https://www.dji.com/mic/specs), [Mic 2](https://www.dji.com/mic-2/specs) and [Mic 3](https://www.dji.com/mic-3/specs).
- [Models.py](Models.py) exports the geometry and renders the light maps. Keep its turn angle, framing and cap displacement in sync with [PracticeMic.swift](../Sources/MenuApp/PracticeMic.swift).

## Rebuild the five additional models

Run from the repository root with Blender 5.3. Ordinary users do not need Blender.

~~~sh
for model in Mini2 Mini2S Mic Mic2 Mic3; do
  blender -b --factory-startup --disable-autoexec --python-exit-code 1 -t 2 \
    -P Artwork/Models.py -- --model "$model" --output build/Art --samples 20 --scene
done
xcrun swift Artwork/PracticeAssets.swift build/Art
xcrun swift Artwork/PracticeAssets.swift --check
swift test --disable-keychain --no-parallel --filter Practice
~~~

Use `--device METAL` for supported Apple GPUs. Use `--proof` to check one view before a full render. Keep editable scenes under `build/`. The import step strips Blender text chunks, including absolute scene paths, without recompressing image data. Run `./Scripts/screenshots.sh` to regenerate the gallery from the actual Metal views and the five localized settings windows. Only the isolated debug build exports screenshots.

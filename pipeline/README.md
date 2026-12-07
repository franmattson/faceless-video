# Faceless video pipeline (free tools only)

- `setup.sh` rebuilds the tools in a fresh cloud machine: Piper TTS with the LibriTTS voice (CC BY 4.0, credit needed), numpy/pillow, and Blender as a Python module.
- `narrate.py STORY OUT` writes the narration+music mix, word-by-word captions and sentence timings.
- `render_story.py TIMING OUT all STORY` builds the original blocky town in Blender and renders each sentence's shots (tags like `aerial_night`, `street_day`, `door_night`, `wrist:37`).
- `assemble3d.py RENDER NARR OUT.mp4` interpolates to 30 fps, upscales to 1080x1920, burns captions and muxes audio.
- Stories live in `../stories/`. Videos are hosted on the `videos` branch and posted through Buffer.

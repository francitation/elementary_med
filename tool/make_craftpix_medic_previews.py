"""Encode the native-resolution medic atlases as enlarged GIFs for visual review."""

from pathlib import Path
import sys

from PIL import Image


workspace = Path(__file__).resolve().parent.parent
folder = (
    Path(sys.argv[1]).resolve()
    if len(sys.argv) > 1
    else workspace / "art" / "sprite-proposals" / "20261014" / "hero-medic-craftpix3-v1"
)
actions = {
    "Idle": ("idle-masked", 220),
    "Idle-unmasked": ("idle-unmasked", 220),
    "MaskPrep": ("mask-prep", 200),
    "Walk": ("walk", 160),
    "Shot": ("shot", 140),
    "Walk+Shot": ("walk-shot", 140),
    "Racharge": ("reload", 180),
    "Attack": ("attack", 150),
    "Cast": ("cast", 180),
    "Dead": ("dead", 250),
}
background = (28, 42, 52)

for source_name, (output_name, duration) in actions.items():
    if not (folder / f"{source_name}.png").exists():
        continue
    source = Image.open(folder / f"{source_name}.png").convert("RGBA")
    assert source.height == 32 and source.width % 32 == 0
    frames = []
    for index in range(source.width // 32):
        cell = source.crop((index * 32, 9, (index + 1) * 32, 32))
        enlarged = cell.resize((256, 184), Image.Resampling.NEAREST)
        preview = Image.new("RGBA", enlarged.size, background + (255,))
        preview.alpha_composite(enlarged)
        frames.append(preview.convert("RGB"))

    palette_strip = Image.new("RGB", (len(frames) * 256, 184), background)
    for index, frame in enumerate(frames):
        palette_strip.paste(frame, (index * 256, 0))
    palette = palette_strip.quantize(colors=255, dither=Image.Dither.NONE)
    indexed = [frame.quantize(palette=palette, dither=Image.Dither.NONE) for frame in frames]
    output = folder / f"{output_name}.gif"
    indexed[0].save(
        output,
        save_all=True,
        append_images=indexed[1:],
        duration=duration,
        loop=0,
        disposal=2,
        optimize=False,
    )
    with Image.open(output) as check:
        assert check.n_frames == len(frames)
        assert check.size == (256, 184)
    print(f"{output.name}: {len(frames)} frames, {duration} ms/frame")

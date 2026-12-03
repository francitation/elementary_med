"""Create GIF previews from recolored sprite strips without changing their frames."""

import argparse
from pathlib import Path

from PIL import Image


parser = argparse.ArgumentParser()
parser.add_argument("variant", type=int, choices=range(1, 5))
parser.add_argument("--stationary-walk", action="store_true")
args = parser.parse_args()
workspace = Path(__file__).resolve().parent.parent
folder = workspace / "art" / "sprite-proposals" / "20261014" / f"craftpix-zombie-{args.variant}-green"
actions = {
    "Walk": 160,
    "Idle": 250,
    "Attack": 140,
    "Hart": 220,
    "Dead": 260,
}
for combined in ("Walk+Attack", "Attack+Walk", "3"):
    if (folder / f"{combined}.png").exists():
        actions[combined] = 140
backdrop = (28, 42, 52)

for action, duration in actions.items():
    if args.stationary_walk and action != "Walk":
        continue
    stationary = action == "Walk" and args.stationary_walk
    source_name = "Walk-stationary.png" if stationary else f"{action}.png"
    source = Image.open(folder / source_name).convert("RGBA")
    assert source.height == 32 and source.width % 32 == 0
    frames = []
    for index in range(source.width // 32):
        cell = source.crop((index * 32, 12, (index + 1) * 32, 32))
        enlarged = cell.resize((256, 160), Image.Resampling.NEAREST)
        preview = Image.new("RGBA", enlarged.size, backdrop + (255,))
        preview.alpha_composite(enlarged)
        frames.append(preview.convert("RGB"))

    palette_strip = Image.new("RGB", (len(frames) * 256, 160), backdrop)
    for index, frame in enumerate(frames):
        palette_strip.paste(frame, (index * 256, 0))
    palette = palette_strip.quantize(colors=255, dither=Image.Dither.NONE)
    indexed = [frame.quantize(palette=palette, dither=Image.Dither.NONE) for frame in frames]
    output_name = "walk-stationary.gif" if stationary else f"{action.lower().replace('+', '-')}.gif"
    output = folder / output_name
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
        assert check.size == (256, 160)
    print(f"{output.name}: {len(frames)} frames, {duration} ms/frame")

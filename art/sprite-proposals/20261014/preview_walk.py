from pathlib import Path
import argparse
import json

from PIL import Image, ImageDraw


folder = Path(__file__).resolve().parent
parser = argparse.ArgumentParser(description="Preview a 4x2 sprite sheet with optional fixed ground alignment.")
parser.add_argument("--source", default="zombie-somnolienta-walk-8-draft-v2.png")
parser.add_argument("--output", default="zombie-somnolienta-walk-8-preview.gif")
parser.add_argument("--duration", type=int, default=100)
parser.add_argument("--align-ground", action="store_true")
parser.add_argument("--show-ground", action="store_true")
args = parser.parse_args()
source = Image.open(folder / args.source).convert("RGBA")
preview_size = (round(320 * (source.width / 4) / (source.height / 2)), 320)
background = (38, 45, 59, 255)
frames = []
cells = []
for index in range(8):
    column, row = index % 4, index // 4
    bounds = (
        round(column * source.width / 4),
        round(row * source.height / 2),
        round((column + 1) * source.width / 4),
        round((row + 1) * source.height / 2),
    )
    cells.append(source.crop(bounds))

# Measure opaque soles, ignoring the generated translucent halo. Align at the
# source resolution, using translation only: never resize or recenter a pose.
sole_bounds = [cell.getchannel("A").point(lambda a: 255 if a >= 240 else 0).getbbox() for cell in cells]
assert all(sole_bounds), "Every frame must contain a visible character."
ground = max(bounds[3] for bounds in sole_bounds)
offsets = [ground - bounds[3] if args.align_ground else 0 for bounds in sole_bounds]
aligned_cells = []
for cell, bounds, offset in zip(cells, sole_bounds, offsets):
    assert bounds[1] + offset >= 0 and bounds[3] + offset <= cell.height
    aligned = Image.new("RGBA", cell.size)
    aligned.alpha_composite(cell, (0, offset))
    aligned_cells.append(aligned)
    frame = aligned.resize(preview_size, Image.Resampling.NEAREST)
    canvas = Image.new("RGBA", frame.size, background)
    canvas.alpha_composite(frame)
    if args.show_ground:
        ground_y = round(ground * preview_size[1] / cell.height)
        ImageDraw.Draw(canvas).line((0, ground_y, canvas.width - 1, ground_y), fill=(91, 154, 170, 255))
    frames.append(canvas.convert("RGB"))

if args.align_ground:
    aligned_bounds = [cell.getchannel("A").point(lambda a: 255 if a >= 240 else 0).getbbox() for cell in aligned_cells]
    assert all(bounds[3] == ground for bounds in aligned_bounds)
    atlas = Image.new("RGBA", source.size)
    for index, cell in enumerate(aligned_cells):
        atlas.paste(cell, (round((index % 4) * source.width / 4), round((index // 4) * source.height / 2)))
    atlas.save((folder / args.output).with_suffix(".png"))
    (folder / args.output).with_suffix(".json").write_text(json.dumps({
        "source": args.source,
        "cell_size": list(cells[0].size),
        "ground_y_exclusive": ground,
        "vertical_offsets": offsets,
        "sole_bottoms_before": [bounds[3] for bounds in sole_bounds],
        "sole_bottoms_after": [bounds[3] for bounds in aligned_bounds],
        "frame_duration_ms": args.duration,
    }, indent=2), encoding="utf-8")

# One shared palette prevents color shifts between GIF frames.
palette_source = Image.new("RGB", (preview_size[0] * 8, preview_size[1]), background[:3])
for index, frame in enumerate(frames):
    palette_source.paste(frame, (index * preview_size[0], 0))
palette = palette_source.quantize(colors=255, dither=Image.Dither.NONE)
indexed = [frame.quantize(palette=palette, dither=Image.Dither.NONE) for frame in frames]
output = folder / args.output
indexed[0].save(
    output,
    save_all=True,
    append_images=indexed[1:],
    duration=args.duration,
    loop=0,
    disposal=2,
    optimize=False,
)
with Image.open(output) as check:
    assert check.n_frames == 8
    assert check.size == preview_size
    durations = []
    for index in range(check.n_frames):
        check.seek(index)
        durations.append(check.info["duration"])
    assert durations == [args.duration] * 8
print(f"{output}: 8 frames, {preview_size}, {args.duration * 8} ms loop")

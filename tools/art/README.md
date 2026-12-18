# Gearbrew ornaments

Edit `Folio.svg` at its original 512 × 256 dimensions. Keep the pixel rectangles in `Gearbrew/Widgets.lua` aligned with each ornament. The minimap uses `Gearbrew.svg` for the brass cog and flask. The letter is drawn with paths. The addon loads the baked TGAs. The regular package command needs no graphics tools.

To regenerate both textures and the listing logo from the repository root with Inkscape and ImageMagick 7, run

```sh
set -e
png=$(mktemp --suffix=.png)
trap 'rm -f "$png"' EXIT
bake_gearbrew_art() {
  inkscape "tools/art/$1.svg" -w "$2" -o "$png"
  magick "$png" -resize "$3" -depth 8 -alpha on -type TrueColorAlpha -compress none \
    -flip -orient BottomLeft -define tga:preserve-orientation=true "Gearbrew/Media/$1.tga"
}
bake_gearbrew_art Folio 1024 512x256
bake_gearbrew_art Gearbrew 512 128x128
inkscape tools/art/Gearbrew.svg -w 512 -o "$PWD/release/Gearbrew.png"
python3 tools/check.py --package
```

Rendering above the target size smooths the fine strokes. The TGAs use 32-bit uncompressed pixels with a bottom-left origin. Check the flask at 32 × 32. The 512 × 512 project PNG stays outside the addon ZIP.

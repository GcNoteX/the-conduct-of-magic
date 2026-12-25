# Item art

One folder per item, listed in `manifest.json`.

- `silhouette.png`: RGBA, upright, tightly cropped, 256 px on the longest side. Opaque pixels are the item; the game builds the board's hex cells from the alpha (8, 11 or 14 cells along the longest side). Openings such as a lute's soundhole are painted as dark recesses, not cut out, so the cells stay connected.
- `icon.png`: 32x32 for the item list. Hand-placed pixels (no downscaling), in the same mind's-eye indigo as the board. A cyan accent appears only where it means something (a gem, the potion, the compass needle).

Every silhouette was checked before it was added: at 8, 11 and 14 cells, in both hex orientations, the cells form one connected piece with no stray clumps.

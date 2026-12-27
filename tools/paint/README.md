# Painted classic and Christmas cats (1.4)

Figma AI paintings (file JgeSZHZeTxkil0DCRKFpzG, nodes 56:2–56:13, exported 1024 px) cut into the app's layers
`paint_<id>_{body,tail,eyes,mouth,purr,meow,shush_eyes,shush_mouth}` (+ `accent`, `tail_accent` for the Christmas cats)
in GlowArt.xcassets.

    pip install opencv-python-headless numpy
    python3 paint.py            # all cats, or: python3 paint.py elf frost
    python3 preview.py blue     # faces side by side → dbg/prev.png

Set SRC/OUT/DBG at the top of paint.py. Face parts (closed eyes, open mouth, annoyed eyes) come from the Glow Fluff
style sheet `sheet_glow.png`. Eye, nose and mouth spots per cat are in the table `C`; the measured spots the app
needs (eyes, tail, ears, hinge, accent box) are printed and written to meta.json, then copied into `Painted.all`
in GlowArt.swift.

Own faces: put a cat's `<id>_purr.png`, `<id>_meow.png` and `<id>_annoyed.png` (edits of the approved picture, 1024 px)
in the OWN folder and paint.py uses them instead of the Glow Fluff parts (own.py). It lines each up with the approved
picture and stops if the cat itself moved. The fur round annoyed eyes is in `shush_mouth`, so that the hue turn of
later copies colours only the eyes.

In-between faces: with `<id>_half.png`, `<id>_almost.png` (eyes closing), `<id>_meowstart.png` and `<id>_shhstart.png`
(a little annoyed) in the same folder, paint.py also writes `half_lids`, `half_eyes`, `almost_lids`, `almost_eyes`,
`meowstart`, `shhstart_eyes` and `shhstart_mouth`. The app fades open → half → almost → closed (`GlowLook.steps`), so half,
almost and purr cover the same area. The `_eyes` layers hold only the eye itself, for the hue turn.

Face parts are saved as the box px 384…896 × 320…768 of the 1280 px canvas (`FACE` in paint.py, `faceBox` in GlowArt.swift);
body, tail and the accent layers are the whole canvas.

Glow Fluff: `python3 glow.py` cuts the same in-between faces for the six Glow cats (`glow_<id>_…`) from their edited
pictures (Figma page "Glow Fluff eye closing"), and `purr` again with fur, so it covers the open eyes. Their other face parts
were only cropped to the same box. Check with `python3 preview.py glow_peach`.

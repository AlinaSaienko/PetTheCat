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

"""Puts the basketball of the intro video through the hoop.

In intro_definitiva.mp4 the shot drops at the rim drawn in front of it
(frames FIX_FROM..FIX_TO), so it reads as passing outside the basket. The
camera holds still there (the backboard moves under 1 level from REFERENCE
to FIX_TO), so the front of the rim and the net are taken from REFERENCE,
where the ball is still above the rim, and laid over the ball: the ball is
seen behind the rim's front and through the net, going in.

    uv run --with numpy --with pillow python -I tools/cinema/cesta_intro_definitiva.py FRAMES

FRAMES is the folder of the video's frames (0001.png..., upscaled 2x as for
mixar_intro_definitiva.py --frames); the frames are changed in place.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

REFERENCE = 31
FIX_FROM = 35
FIX_TO = 38
## The hoop (rim and net) in the 1280x720 video, as left, top, right, bottom.
HOOP = (590, 100, 700, 215)
## The camera looks up at the rim, so its front (nearer) edge is the upper
## arc; the red band under it is the rim's inside and back, which stays
## behind the ball. Per column, the first RIM_FRONT px (in the 1280 video) of
## rim colour from the top are the front edge.
RIM_FRONT = 5


def masks(reference, box, scale):
    """The front rim and net pixels of [reference] inside [box]."""
    left, top, right, bottom = box
    area = reference[top:bottom, left:right] / 255.0
    r, g, b = area[..., 0], area[..., 1], area[..., 2]
    rim = (r > 0.3) & (r - g > 0.2) & (r - b > 0.25)
    rim_front = np.zeros_like(rim)
    thickness = int(round(RIM_FRONT * scale))
    for column in range(rim.shape[1]):
        rows = np.where(rim[:, column])[0]
        if rows.size:
            first = rows[0]
            run = rows[(rows >= first) & (rows < first + thickness)]
            rim_front[run, column] = True
    # The net's strands: light, unsaturated, below the front rim's top.
    # (the backboard behind is lighter grey, about 0.76: the strands are whiter)
    white = (area.min(axis=2) > 0.86) & (np.ptp(area, axis=2) < 0.16)
    rim_top = np.where(rim_front.any(axis=1))[0].min()
    net = white.copy()
    net[: rim_top + thickness, :] = False
    return rim_front, net


def feather(mask, scale):
    image = Image.fromarray((mask * 255).astype(np.uint8))
    image = image.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(0.6 * scale))
    return np.asarray(image, dtype=np.float64)[..., None] / 255.0


def main():
    folder = sys.argv[1]
    path = lambda frame: os.path.join(folder, "%04d.png" % frame)
    reference = np.asarray(Image.open(path(REFERENCE)).convert("RGB"), dtype=np.float64)
    scale = reference.shape[1] / 1280.0
    box = tuple(int(round(v * scale)) for v in HOOP)
    rim_front, net = masks(reference, box, scale)
    over = feather(rim_front | net, scale)
    left, top, right, bottom = box
    for frame in range(FIX_FROM, FIX_TO + 1):
        image = np.asarray(Image.open(path(frame)).convert("RGB"), dtype=np.float64).copy()
        area = image[top:bottom, left:right]
        image[top:bottom, left:right] = area * (1.0 - over) + reference[top:bottom, left:right] * over
        Image.fromarray(np.clip(image, 0, 255).astype(np.uint8)).save(path(frame))
    print(f"cesta: quadros {FIX_FROM}-{FIX_TO} com o aro e a rede do quadro {REFERENCE} "
          f"({int(rim_front.sum())} px de aro, {int(net.sum())} px de rede)")


if __name__ == "__main__":
    sys.exit(main())

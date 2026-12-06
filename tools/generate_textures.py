#!/usr/bin/env python3
"""Runehold-accurate botanical foliage, pine bough, wheat, surface & sleek character sprite generator."""

from pathlib import Path
import numpy as np
from PIL import Image

ROOT_DIR = Path(__file__).resolve().parent.parent
TEX_DIR = ROOT_DIR / "assets" / "textures"
SPRITE_DIR = ROOT_DIR / "assets" / "sprites"
RELIC_DIR = SPRITE_DIR / "relics"
SKILL_DIR = SPRITE_DIR / "skills"
TEX_DIR.mkdir(parents=True, exist_ok=True)
SPRITE_DIR.mkdir(parents=True, exist_ok=True)
RELIC_DIR.mkdir(parents=True, exist_ok=True)
SKILL_DIR.mkdir(parents=True, exist_ok=True)


def hex_rgba(h: str, a: int = 255) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def hex_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def save_rgb(path: Path, arr: np.ndarray) -> None:
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB").save(path)


def save_rgba(path: Path, arr: np.ndarray) -> None:
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGBA").save(path)


def add_outline(canvas: np.ndarray, outline_col: tuple[int, int, int, int]) -> np.ndarray:
    h, w, _ = canvas.shape
    alpha = canvas[:, :, 3] > 0
    out = canvas.copy()
    for y in range(h):
        for x in range(w):
            if alpha[y, x]:
                continue
            for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and alpha[ny, nx]:
                    out[y, x] = outline_col
                    break
    return out


def fill_rect(c: np.ndarray, x0: int, y0: int, x1: int, y1: int, col: tuple[int, int, int, int]) -> None:
    h, w, _ = c.shape
    cx0, cx1 = max(0, x0), min(w - 1, x1)
    cy0, cy1 = max(0, y0), min(h - 1, y1)
    if cx0 <= cx1 and cy0 <= cy1:
        c[cy0:cy1 + 1, cx0:cx1 + 1] = col


def fill_ellipse(c: np.ndarray, cx: float, cy: float, rx: float, ry: float, col: tuple[int, int, int, int]) -> None:
    h, w, _ = c.shape
    for y in range(max(0, int(cy - ry - 1)), min(h, int(cy + ry + 2))):
        for x in range(max(0, int(cx - rx - 1)), min(w, int(cx + rx + 2))):
            if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0:
                c[y, x] = col


def draw_line(c: np.ndarray, x0: int, y0: int, x1: int, y1: int, col: tuple[int, int, int, int], thick: int = 1) -> None:
    steps = max(abs(x1 - x0), abs(y1 - y0), 1)
    for i in range(steps + 1):
        t = i / steps
        x = int(round(x0 + (x1 - x0) * t))
        y = int(round(y0 + (y1 - y0) * t))
        fill_rect(c, x, y, x + thick - 1, y + thick - 1, col)


def draw_hero_frame(row: int, col_idx: int) -> np.ndarray:
    """48x48 sleek dark-fantasy hooded horned hero matching Runehold proportions."""
    f = np.zeros((48, 48, 4), dtype=np.uint8)
    outline = hex_rgba("#1E1926")  # Soft plum-charcoal outline
    hood_d = hex_rgba("#2B283A")
    hood_m = hex_rgba("#403C54")
    hood_h = hex_rgba("#5A5673")
    void_face = hex_rgba("#0E0B13")
    horn_b = hex_rgba("#9A8E85")
    horn_t = hex_rgba("#DBD1C5")
    fur_d = hex_rgba("#767582")
    fur_m = hex_rgba("#9D9CA8")
    fur_h = hex_rgba("#CECDD9")
    cloak_d = hex_rgba("#241F30")
    cloak_m = hex_rgba("#362F48")
    tunic_m = hex_rgba("#4A3959")
    belt = hex_rgba("#593A24")
    gold = hex_rgba("#CFA048")
    boot = hex_rgba("#1C1721")
    steel_d = hex_rgba("#586373")
    steel_h = hex_rgba("#B6C4D6")
    hilt = hex_rgba("#7D522D")

    bob = 1 if (row == 0 and col_idx in (1, 2)) or (row == 1 and col_idx in (1, 3)) else 0
    step_l = -2 if (row == 1 and col_idx == 1) else (1 if (row == 1 and col_idx == 3) else 0)
    step_r = 1 if (row == 1 and col_idx == 1) else (-2 if (row == 1 and col_idx == 3) else 0)
    lunge = 3 if (row == 2 and col_idx in (1, 2)) else 0
    cx = 23 + lunge

    # Slimmer boots
    fill_rect(f, cx - 4 + step_l, 42, cx - 2 + step_l, 46, boot)
    fill_rect(f, cx + 1 + step_r, 42, cx + 3 + step_r, 46, boot)

    # Diagonal back weapon hilt
    draw_line(f, cx - 8, 13 + bob, cx - 3, 21 + bob, hilt, 1)
    fill_rect(f, cx - 9, 11 + bob, cx - 8, 13 + bob, gold)

    # Tapered dark cloak & tunic (slimmer silhouette)
    fill_ellipse(f, cx - 1, 34 + bob, 7.2, 8.8, cloak_d)
    fill_rect(f, cx - 6, 28 + bob, cx + 5, 40 + bob, cloak_m)
    fill_rect(f, cx - 4, 29 + bob, cx + 3, 39 + bob, tunic_m)
    fill_rect(f, cx - 7, 37 + bob, cx - 6, 42 + bob, cloak_d)
    fill_rect(f, cx + 4, 37 + bob, cx + 6, 42 + bob, cloak_d)

    # Slim torso + belt
    fill_rect(f, cx - 5, 22 + bob, cx + 5, 30 + bob, cloak_m)
    fill_rect(f, cx - 5, 29 + bob, cx + 5, 30 + bob, belt)
    f[29 + bob, cx] = gold
    f[30 + bob, cx] = gold

    # Asymmetric layered fur shoulder mantle
    fill_ellipse(f, cx, 21 + bob, 7.8, 3.6, fur_d)
    fill_rect(f, cx - 7, 19 + bob, cx + 7, 22 + bob, fur_m)
    fill_rect(f, cx - 6, 18 + bob, cx - 2, 20 + bob, fur_h)
    fill_rect(f, cx + 2, 19 + bob, cx + 6, 21 + bob, fur_h)

    # Hooded head with pitch-black shadow interior
    fill_ellipse(f, cx, 13 + bob, 6.0, 5.8, hood_d)
    fill_ellipse(f, cx, 12 + bob, 5.0, 4.8, hood_m)
    fill_rect(f, cx - 2, 8 + bob, cx + 2, 10 + bob, hood_h)
    fill_ellipse(f, cx + 1, 14 + bob, 3.2, 3.3, void_face)

    # Sleek curved pale horns
    draw_line(f, cx - 5, 11 + bob, cx - 8, 7 + bob, horn_b, 1)
    draw_line(f, cx - 8, 7 + bob, cx - 7, 4 + bob, horn_t, 1)
    draw_line(f, cx + 4, 11 + bob, cx + 7, 7 + bob, horn_b, 1)
    draw_line(f, cx + 7, 7 + bob, cx + 6, 4 + bob, horn_t, 1)

    # Sleek weapon
    if row == 2:
        if col_idx == 0:
            draw_line(f, cx + 4, 21 + bob, cx - 4, 10 + bob, steel_d, 2)
            draw_line(f, cx + 4, 20 + bob, cx - 4, 9 + bob, steel_h, 1)
        elif col_idx in (1, 2):
            draw_line(f, cx + 6, 25 + bob, cx + 20, 29 + bob, steel_d, 2)
            draw_line(f, cx + 7, 24 + bob, cx + 21, 28 + bob, steel_h, 1)
            fill_rect(f, cx + 5, 24 + bob, cx + 7, 26 + bob, gold)
        else:
            draw_line(f, cx + 6, 28 + bob, cx + 15, 37 + bob, steel_d, 2)
            draw_line(f, cx + 7, 27 + bob, cx + 16, 36 + bob, steel_h, 1)
    else:
        fill_rect(f, cx + 4, 23 + bob, cx + 7, 25 + bob, gold)
        draw_line(f, cx + 6, 23 + bob, cx + 13, 14 + bob, steel_d, 2)
        draw_line(f, cx + 6, 22 + bob, cx + 13, 13 + bob, steel_h, 1)

    return add_outline(f, outline)


def set_px(c: np.ndarray, x: int, y: int, col: tuple[int, int, int, int]) -> None:
    h, w, _ = c.shape
    if 0 <= x < w and 0 <= y < h:
        c[y, x] = col


def draw_knight_frame(row: int, col_idx: int) -> np.ndarray:
    """64x64 heroic Knight with crested steel visor helm, flowing sapphire cape, kite shield & greatsword."""
    f = np.zeros((64, 64, 4), dtype=np.uint8)
    outline = hex_rgba("#181320")
    cape_dd = hex_rgba("#14244A")
    cape_d = hex_rgba("#1F396E")
    cape_m = hex_rgba("#325EA8")
    cape_h = hex_rgba("#5488DB")
    cream = hex_rgba("#EFE6CF")
    cream_s = hex_rgba("#BDB095")
    steel_dd = hex_rgba("#323B4D")
    steel_d = hex_rgba("#4E5D78")
    steel_m = hex_rgba("#8296B5")
    steel_h = hex_rgba("#DCE8FA")
    blade_hi = hex_rgba("#F7FBFF")
    gold_d = hex_rgba("#A37421")
    gold = hex_rgba("#EBBA4B")
    gold_h = hex_rgba("#FFE794")
    plume_d = hex_rgba("#851929")
    plume_h = hex_rgba("#E03E4F")
    visor = hex_rgba("#0F131F")
    eye_glow = hex_rgba("#FFD966")
    boot_d = hex_rgba("#1D161A")
    boot_m = hex_rgba("#3B2C30")

    bob = 1 if (row == 0 and col_idx in (1, 2)) or (row == 1 and col_idx in (1, 3)) else 0
    step_l = -3 if (row == 1 and col_idx == 1) else (2 if (row == 1 and col_idx == 3) else 0)
    step_r = 2 if (row == 1 and col_idx == 1) else (-3 if (row == 1 and col_idx == 3) else 0)
    lunge = -1 if (row == 2 and col_idx == 0) else (3 if (row == 2 and col_idx in (1, 2)) else 1 if row == 2 else 0)
    flutter = 3 if (row in (1, 2)) else (1 if col_idx in (1, 2) else 0)
    cx = 28 + lunge

    # Dramatic sweeping crimson plume
    draw_line(f, cx - 1, 8 + bob, cx - 10 - flutter, 11 + bob, plume_h, 3)
    draw_line(f, cx - 6 - flutter, 11 + bob, cx - 15 - flutter, 16 + bob, plume_d, 2)
    set_px(f, cx - 16 - flutter, 17 + bob, plume_h)

    # Flowing sapphire & cream cape billowing behind
    fill_ellipse(f, cx - 7 - flutter, 43 + bob, 9.5, 11.2, cape_dd)
    draw_line(f, cx - 4, 30 + bob, cx - 14 - flutter, 50 + bob, cape_d, 5)
    draw_line(f, cx - 3, 31 + bob, cx - 12 - flutter, 48 + bob, cape_m, 4)
    fill_rect(f, cx - 8 - flutter, 33 + bob, cx + 3, 48 + bob, cape_m)
    fill_rect(f, cx - 5, 34 + bob, cx + 1, 46 + bob, cream_s)
    fill_rect(f, cx - 14 - flutter, 49 + bob, cx - 9 - flutter, 54 + bob, cape_h)

    # Armored greaves & boots
    fill_rect(f, cx - 6 + step_l, 48, cx - 2 + step_l, 58, boot_d)
    fill_rect(f, cx - 6 + step_l, 48, cx - 3 + step_l, 53, steel_m)
    fill_rect(f, cx - 5 + step_l, 56, cx - 1 + step_l, 58, boot_m)
    fill_rect(f, cx + 2 + step_r, 48, cx + 6 + step_r, 58, boot_d)
    fill_rect(f, cx + 2 + step_r, 48, cx + 5 + step_r, 53, steel_m)
    fill_rect(f, cx + 3 + step_r, 56, cx + 7 + step_r, 58, boot_m)

    # Breastplate, ivory surcoat & royal gold cross
    fill_rect(f, cx - 7, 27 + bob, cx + 7, 42 + bob, steel_d)
    fill_rect(f, cx - 6, 28 + bob, cx + 6, 40 + bob, steel_m)
    fill_rect(f, cx - 5, 29 + bob, cx + 5, 44 + bob, cream)
    fill_rect(f, cx - 4, 30 + bob, cx + 4, 36 + bob, cape_m)
    fill_rect(f, cx - 1, 30 + bob, cx + 1, 41 + bob, gold)
    fill_rect(f, cx - 4, 32 + bob, cx + 4, 34 + bob, gold)
    fill_rect(f, cx - 7, 39 + bob, cx + 7, 42 + bob, gold_d)
    fill_rect(f, cx - 6, 39 + bob, cx + 6, 41 + bob, gold)

    # Layered spiked pauldrons
    fill_ellipse(f, cx - 8, 28 + bob, 4.4, 3.4, steel_dd)
    fill_ellipse(f, cx - 8, 27 + bob, 3.4, 2.4, steel_m)
    fill_rect(f, cx - 10, 26 + bob, cx - 7, 27 + bob, gold)
    fill_ellipse(f, cx + 8, 28 + bob, 4.4, 3.4, steel_d)
    fill_ellipse(f, cx + 8, 27 + bob, 3.5, 2.4, steel_h)
    fill_rect(f, cx + 7, 26 + bob, cx + 10, 27 + bob, gold)

    # Royal Heater Shield on left flank
    fill_rect(f, cx - 14, 30 + bob, cx - 4, 43 + bob, steel_dd)
    draw_line(f, cx - 13, 43 + bob, cx - 9, 47 + bob, steel_dd, 2)
    draw_line(f, cx - 5, 43 + bob, cx - 9, 47 + bob, steel_dd, 2)
    fill_rect(f, cx - 13, 31 + bob, cx - 5, 42 + bob, cape_m)
    fill_rect(f, cx - 12, 32 + bob, cx - 8, 38 + bob, cape_h)
    fill_rect(f, cx - 10, 33 + bob, cx - 8, 41 + bob, gold)
    fill_rect(f, cx - 12, 35 + bob, cx - 6, 37 + bob, gold)

    # Great Visored Helm & glowing amber slits
    fill_ellipse(f, cx, 18 + bob, 7.6, 7.8, steel_dd)
    fill_ellipse(f, cx, 17 + bob, 6.6, 6.6, steel_m)
    fill_ellipse(f, cx + 1, 14 + bob, 4.2, 3.2, steel_h)
    fill_rect(f, cx - 2, 8 + bob, cx + 2, 11 + bob, gold)
    fill_rect(f, cx - 1, 7 + bob, cx + 1, 9 + bob, gold_h)
    fill_rect(f, cx - 3, 18 + bob, cx + 6, 21 + bob, visor)
    fill_rect(f, cx - 2, 22 + bob, cx + 5, 25 + bob, steel_h)
    fill_rect(f, cx + 1, 19 + bob, cx + 2, 20 + bob, eye_glow)
    fill_rect(f, cx + 4, 19 + bob, cx + 5, 20 + bob, eye_glow)

    # Broadsword cleanly framed within 64x64
    if row == 2:
        if col_idx == 0:
            draw_line(f, cx + 5, 30 + bob, cx - 6, 10 + bob, steel_d, 3)
            draw_line(f, cx + 5, 29 + bob, cx - 6, 9 + bob, blade_hi, 1)
            fill_rect(f, cx + 3, 29 + bob, cx + 8, 33 + bob, gold)
        elif col_idx in (1, 2):
            draw_line(f, cx + 7, 32 + bob, cx + 27, 33 + bob, steel_d, 4)
            draw_line(f, cx + 8, 31 + bob, cx + 28, 32 + bob, blade_hi, 2)
            draw_line(f, cx + 12, 30 + bob, cx + 27, 30 + bob, hex_rgba("#AEE8FF", 210), 1)
            fill_rect(f, cx + 5, 29 + bob, cx + 9, 36 + bob, gold)
            fill_rect(f, cx + 6, 31 + bob, cx + 8, 34 + bob, gold_h)
        else:
            draw_line(f, cx + 6, 36 + bob, cx + 23, 50 + bob, steel_d, 3)
            draw_line(f, cx + 7, 35 + bob, cx + 24, 49 + bob, steel_h, 1)
            fill_rect(f, cx + 4, 34 + bob, cx + 8, 38 + bob, gold)
    else:
        draw_line(f, cx + 7, 31 + bob, cx + 21, 14 + bob, steel_d, 3)
        draw_line(f, cx + 7, 30 + bob, cx + 21, 13 + bob, blade_hi, 1)
        fill_rect(f, cx + 5, 29 + bob, cx + 10, 33 + bob, gold)
        fill_rect(f, cx + 4, 33 + bob, cx + 6, 36 + bob, plume_h)

    return add_outline(f, outline)


def draw_wizard_frame(row: int, col_idx: int) -> np.ndarray:
    """64x64 Grand Wizard with tapered pointed starry hat, flared high collar, crimson robe & cyan orb staff."""
    f = np.zeros((64, 64, 4), dtype=np.uint8)
    outline = hex_rgba("#181320")
    robe_dd = hex_rgba("#3B0D17")
    robe_d = hex_rgba("#6E1B28")
    robe_m = hex_rgba("#A82E3D")
    robe_h = hex_rgba("#D64B58")
    hat_d = hex_rgba("#1B1D3D")
    hat_m = hex_rgba("#2E3469")
    hat_h = hex_rgba("#525DA8")
    mantle_s = hex_rgba("#C2B193")
    mantle = hex_rgba("#EFE4CC")
    gold_d = hex_rgba("#A6721F")
    gold = hex_rgba("#F2BF4E")
    skin_s = hex_rgba("#DBA57D")
    skin = hex_rgba("#F5CCA8")
    hair_d = hex_rgba("#181524")
    hair_m = hex_rgba("#2D2742")
    eye = hex_rgba("#1C2236")
    wood_d = hex_rgba("#543118")
    wood = hex_rgba("#8A542B")
    orb_a = hex_rgba("#269ECC", 190)
    orb = hex_rgba("#4AEBFF")
    orb_hi = hex_rgba("#E8FCFF")
    boot = hex_rgba("#22181E")

    bob = 1 if (row == 0 and col_idx in (1, 2)) or (row == 1 and col_idx in (1, 3)) else 0
    step_l = -3 if (row == 1 and col_idx == 1) else (2 if (row == 1 and col_idx == 3) else 0)
    step_r = 2 if (row == 1 and col_idx == 1) else (-3 if (row == 1 and col_idx == 3) else 0)
    cast = -1 if (row == 2 and col_idx == 0) else (3 if (row == 2 and col_idx in (1, 2)) else 1 if row == 2 else 0)
    cx = 29 + cast

    # Boots
    fill_rect(f, cx - 5 + step_l, 53, cx - 2 + step_l, 59, boot)
    fill_rect(f, cx + 2 + step_r, 53, cx + 5 + step_r, 59, boot)

    # Layered flowing crimson robes & golden filigree
    fill_ellipse(f, cx, 46 + bob, 9.2, 10.6, robe_dd)
    fill_rect(f, cx - 8, 35 + bob, cx + 8, 54 + bob, robe_d)
    fill_rect(f, cx - 6, 36 + bob, cx + 6, 52 + bob, robe_m)
    fill_rect(f, cx - 3, 36 + bob, cx + 3, 51 + bob, robe_h)
    fill_rect(f, cx - 7, 51 + bob, cx + 7, 54 + bob, gold)
    fill_rect(f, cx - 7, 36 + bob, cx + 7, 38 + bob, gold_d)
    fill_rect(f, cx - 2, 36 + bob, cx + 2, 39 + bob, orb)

    # Dark tunic torso + flared cream/crimson mage mantle collar (separated cleanly from face)
    fill_ellipse(f, cx, 32 + bob, 9.4, 4.6, robe_d)
    fill_rect(f, cx - 8, 28 + bob, cx + 8, 34 + bob, robe_m)
    fill_rect(f, cx - 7, 29 + bob, cx + 7, 33 + bob, mantle_s)
    fill_rect(f, cx - 6, 28 + bob, cx + 6, 32 + bob, mantle)
    # High flared wing-collar points on sides of neck
    draw_line(f, cx - 6, 29 + bob, cx - 9, 23 + bob, mantle, 3)
    draw_line(f, cx + 6, 29 + bob, cx + 9, 23 + bob, mantle, 3)
    fill_rect(f, cx - 3, 27 + bob, cx + 3, 29 + bob, skin_s)  # neck shadow
    fill_rect(f, cx - 1, 29 + bob, cx + 1, 32 + bob, gold)

    # Expressive face & dark spiky mage hair
    fill_ellipse(f, cx + 1, 22 + bob, 4.8, 4.8, skin)
    fill_rect(f, cx - 5, 19 + bob, cx - 2, 26 + bob, hair_d)
    fill_rect(f, cx - 4, 18 + bob, cx + 4, 21 + bob, hair_m)
    fill_rect(f, cx, 22 + bob, cx + 1, 24 + bob, eye)
    fill_rect(f, cx + 3, 22 + bob, cx + 4, 24 + bob, eye)
    set_px(f, cx, 22 + bob, orb)
    set_px(f, cx + 3, 22 + bob, orb)

    # Tall Pointed Grand Wizard Hat curving gracefully back
    fill_ellipse(f, cx, 18 + bob, 11.4, 2.6, hat_d)
    fill_ellipse(f, cx, 17 + bob, 9.6, 1.8, hat_m)
    fill_rect(f, cx - 5, 15 + bob, cx + 5, 17 + bob, gold)
    draw_line(f, cx - 4, 15 + bob, cx - 1, 8 + bob, hat_m, 6)
    draw_line(f, cx - 2, 9 + bob, cx - 7, 4 + bob, hat_m, 4)
    draw_line(f, cx - 6, 4 + bob, cx - 12, 7 + bob, hat_d, 3)
    draw_line(f, cx - 3, 12 + bob, cx - 1, 6 + bob, hat_h, 2)
    set_px(f, cx + 1, 16 + bob, orb_hi)

    # Grand Arcane Staff + glowing cyan crystal orb + floating rune wisp
    if row == 2:
        if col_idx == 0:
            draw_line(f, cx + 7, 46 + bob, cx + 11, 15 + bob, wood_d, 3)
            draw_line(f, cx + 7, 45 + bob, cx + 11, 15 + bob, wood, 1)
            fill_ellipse(f, cx + 11, 12 + bob, 4.2, 4.2, orb_a)
            fill_ellipse(f, cx + 11, 12 + bob, 2.8, 2.8, orb)
            fill_rect(f, cx + 10, 11 + bob, cx + 12, 13 + bob, orb_hi)
        elif col_idx in (1, 2):
            draw_line(f, cx + 5, 36 + bob, cx + 23, 21 + bob, wood_d, 3)
            draw_line(f, cx + 5, 35 + bob, cx + 23, 20 + bob, wood, 1)
            fill_rect(f, cx + 20, 18 + bob, cx + 24, 23 + bob, gold)
            fill_ellipse(f, cx + 24, 19 + bob, 5.0, 5.0, orb_a)
            fill_ellipse(f, cx + 24, 19 + bob, 3.4, 3.4, orb)
            fill_rect(f, cx + 23, 18 + bob, cx + 26, 20 + bob, orb_hi)
            set_px(f, cx + 24, 13 + bob, orb_hi)
            set_px(f, cx + 24, 25 + bob, orb_hi)
            set_px(f, cx + 29, 19 + bob, orb_hi)
        else:
            draw_line(f, cx + 7, 45 + bob, cx + 16, 22 + bob, wood_d, 3)
            fill_ellipse(f, cx + 16, 19 + bob, 3.4, 3.4, orb)
            fill_rect(f, cx + 15, 18 + bob, cx + 17, 20 + bob, orb_hi)
    else:
        draw_line(f, cx + 9, 54 + bob, cx + 12, 17 + bob, wood_d, 3)
        draw_line(f, cx + 9, 53 + bob, cx + 12, 17 + bob, wood, 1)
        fill_rect(f, cx + 10, 15 + bob, cx + 14, 19 + bob, gold)
        fill_ellipse(f, cx + 12, 13 + bob, 4.0, 4.0, orb_a)
        fill_ellipse(f, cx + 12, 13 + bob, 2.8, 2.8, orb)
        fill_rect(f, cx + 11, 12 + bob, cx + 13, 14 + bob, orb_hi)
        wisp_y = 25 + (col_idx % 2) * 2
        fill_rect(f, cx - 12, wisp_y + bob, cx - 10, wisp_y + 2 + bob, orb)
        set_px(f, cx - 11, wisp_y + 1 + bob, orb_hi)

    return add_outline(f, outline)


def draw_assassin_frame(row: int, col_idx: int) -> np.ndarray:
    """64x64 Shadow Assassin with spiky crimson hair, mask, amethyst scarf & rapid R/L dual blades."""
    f = np.zeros((64, 64, 4), dtype=np.uint8)
    outline = hex_rgba("#16101E")
    cloak_dd = hex_rgba("#1A1228")
    cloak_d = hex_rgba("#2B1C42")
    cloak_m = hex_rgba("#523280")
    scarf_h = hex_rgba("#8A56CF")
    tunic_d = hex_rgba("#7D501A")
    tunic_m = hex_rgba("#CC892B")
    tunic_h = hex_rgba("#F2B84B")
    hair_dd = hex_rgba("#5E121E")
    hair_d = hex_rgba("#9E2233")
    hair_m = hex_rgba("#DE4354")
    hair_h = hex_rgba("#FF737D")
    skin = hex_rgba("#F2C9A8")
    eye_glow = hex_rgba("#72F3FF")
    leather = hex_rgba("#4A2D20")
    steel_d = hex_rgba("#6E7D94")
    blade = hex_rgba("#DCE8F7")
    edge_v = hex_rgba("#B366FF")
    edge_g = hex_rgba("#4DF29B")
    boot = hex_rgba("#1A1421")

    bob = 1 if (row == 0 and col_idx in (1, 2)) or (row == 1 and col_idx in (1, 3)) else 0
    step_l = -3 if (row == 1 and col_idx == 1) else (3 if (row == 1 and col_idx == 3) else 0)
    step_r = 3 if (row == 1 and col_idx == 1) else (-3 if (row == 1 and col_idx == 3) else 0)
    crouch = 2 if (row in (1, 2)) else 0
    lunge = -2 if (row == 2 and col_idx == 0) else (4 if (row == 2 and col_idx in (1, 2)) else 2 if row == 2 else 0)
    trail = 4 if (row in (1, 2)) else (col_idx % 2) * 2
    cx = 28 + lunge

    # Long flowing amethyst scarf whipping behind
    draw_line(f, cx - 3, 26 + bob + crouch, cx - 16 - trail, 23 + bob, cloak_m, 4)
    draw_line(f, cx - 10 - trail, 24 + bob, cx - 21 - trail, 28 + bob, scarf_h, 2)
    draw_line(f, cx - 5, 28 + bob + crouch, cx - 14 - trail, 33 + bob, cloak_d, 3)

    # Agile greaves & boots
    fill_rect(f, cx - 6 + step_l, 48, cx - 2 + step_l, 59, boot)
    fill_rect(f, cx - 5 + step_l, 50, cx - 3 + step_l, 52, cloak_m)
    fill_rect(f, cx + 2 + step_r, 48, cx + 6 + step_r, 59, boot)
    fill_rect(f, cx + 3 + step_r, 50, cx + 5 + step_r, 52, cloak_m)

    # Split shadow coat + ochre assassin vest + crossed leather straps + venom belt
    fill_rect(f, cx - 6, 39 + bob + crouch, cx + 6, 51 + bob, cloak_dd)
    fill_rect(f, cx - 8, 44 + bob, cx - 5, 54 + bob, cloak_d)
    fill_rect(f, cx + 4, 44 + bob, cx + 7, 54 + bob, cloak_d)
    fill_rect(f, cx - 6, 27 + bob + crouch, cx + 6, 41 + bob + crouch, tunic_d)
    fill_rect(f, cx - 5, 28 + bob + crouch, cx + 5, 39 + bob + crouch, tunic_m)
    draw_line(f, cx - 4, 28 + bob + crouch, cx + 4, 37 + bob + crouch, leather, 2)
    fill_rect(f, cx - 2, 29 + bob + crouch, cx + 2, 33 + bob + crouch, tunic_h)
    fill_rect(f, cx - 6, 38 + bob + crouch, cx + 6, 41 + bob + crouch, leather)
    fill_rect(f, cx - 5, 38 + bob + crouch, cx - 3, 41 + bob + crouch, edge_g)
    fill_rect(f, cx + 3, 38 + bob + crouch, cx + 5, 41 + bob + crouch, steel_d)
    fill_rect(f, cx - 7, 24 + bob + crouch, cx + 7, 28 + bob + crouch, cloak_m)

    # Face, dark ninja scarf mask, sharp cyan eyes & wild spiky crimson anime hair
    fill_ellipse(f, cx + 1, 18 + bob + crouch, 5.2, 5.2, skin)
    fill_rect(f, cx - 5, 19 + bob + crouch, cx + 6, 25 + bob + crouch, cloak_dd)
    fill_rect(f, cx - 1, 17 + bob + crouch, cx + 1, 18 + bob + crouch, eye_glow)
    fill_rect(f, cx + 3, 17 + bob + crouch, cx + 5, 18 + bob + crouch, eye_glow)
    # Wild jagged crimson hair spikes (no baseball cap bill!)
    fill_ellipse(f, cx - 1, 13 + bob + crouch, 6.2, 4.6, hair_d)
    fill_rect(f, cx - 4, 10 + bob + crouch, cx + 4, 14 + bob + crouch, hair_m)
    draw_line(f, cx - 2, 10 + bob + crouch, cx - 7, 7 + bob + crouch, hair_m, 2)
    draw_line(f, cx + 1, 10 + bob + crouch, cx + 3, 6 + bob + crouch, hair_h, 2)
    draw_line(f, cx - 5, 13 + bob + crouch, cx - 9, 12 + bob + crouch, hair_dd, 2)
    draw_line(f, cx + 3, 12 + bob + crouch, cx + 7, 15 + bob + crouch, hair_m, 2)
    draw_line(f, cx + 1, 13 + bob + crouch, cx + 2, 17 + bob + crouch, hair_d, 1)

    # Dual Curved Blades: alternate cleanly R -> L -> Twin X-Cross during Attack
    if row == 2:
        if col_idx == 0:
            draw_line(f, cx + 5, 29 + bob, cx - 4, 18 + bob, steel_d, 3)
            draw_line(f, cx + 4, 28 + bob, cx - 5, 17 + bob, blade, 2)
            draw_line(f, cx - 5, 32 + bob, cx - 16, 24 + bob, blade, 2)
            draw_line(f, cx - 6, 31 + bob, cx - 17, 23 + bob, edge_v, 1)
        elif col_idx == 1:
            # RIGHT BLADE lunging forward high-mid + violet energy edge
            draw_line(f, cx + 6, 30 + bob, cx + 26, 25 + bob, steel_d, 3)
            draw_line(f, cx + 7, 29 + bob, cx + 27, 24 + bob, blade, 2)
            draw_line(f, cx + 11, 27 + bob, cx + 28, 23 + bob, edge_v, 1)
            # Left blade pulled back coiled at waist
            draw_line(f, cx - 4, 34 + bob, cx - 14, 31 + bob, blade, 2)
            draw_line(f, cx - 5, 35 + bob, cx - 15, 32 + bob, edge_g, 1)
        elif col_idx == 2:
            # LEFT BLADE cross-sweeping forward low-mid + emerald energy edge
            draw_line(f, cx + 5, 28 + bob, cx + 25, 38 + bob, steel_d, 3)
            draw_line(f, cx + 6, 27 + bob, cx + 26, 37 + bob, blade, 2)
            draw_line(f, cx + 10, 28 + bob, cx + 27, 36 + bob, edge_g, 1)
            # Right blade coiled back low
            draw_line(f, cx - 2, 37 + bob, cx - 12, 43 + bob, blade, 2)
            draw_line(f, cx - 3, 38 + bob, cx - 13, 44 + bob, edge_v, 1)
        else:
            # Simultaneous Twin X-Slash finish!
            draw_line(f, cx + 6, 30 + bob, cx + 23, 21 + bob, blade, 2)
            draw_line(f, cx + 7, 29 + bob, cx + 24, 20 + bob, edge_v, 1)
            draw_line(f, cx + 6, 34 + bob, cx + 22, 44 + bob, blade, 2)
            draw_line(f, cx + 7, 35 + bob, cx + 23, 45 + bob, edge_g, 1)
    else:
        draw_line(f, cx + 6, 33 + bob + crouch, cx + 19, 25 + bob + crouch, steel_d, 3)
        draw_line(f, cx + 7, 32 + bob + crouch, cx + 20, 24 + bob + crouch, blade, 2)
        draw_line(f, cx + 11, 29 + bob + crouch, cx + 20, 23 + bob + crouch, edge_v, 1)
        draw_line(f, cx - 6, 33 + bob + crouch, cx - 16, 41 + bob + crouch, steel_d, 3)
        draw_line(f, cx - 7, 32 + bob + crouch, cx - 17, 40 + bob + crouch, blade, 2)
        draw_line(f, cx - 10, 34 + bob + crouch, cx - 17, 41 + bob + crouch, edge_g, 1)

    return add_outline(f, outline)


def draw_hunter_frame(row: int, col_idx: int) -> np.ndarray:
    """64x64 Ranger Hunter with emerald cloak, golden hair, quiver & gilded recurve bow."""
    f = np.zeros((64, 64, 4), dtype=np.uint8)
    outline = hex_rgba("#181320")
    tunic_d = hex_rgba("#3D251F")
    tunic_m = hex_rgba("#6E4436")
    cape_d = hex_rgba("#244528")
    cape_m = hex_rgba("#3C6E42")
    cape_h = hex_rgba("#63A366")
    hair_d = hex_rgba("#A87A32")
    hair_m = hex_rgba("#D9A84E")
    hair_h = hex_rgba("#FFE07D")
    skin = hex_rgba("#F5CCA8")
    skin_s = hex_rgba("#D9A47B")
    eye = hex_rgba("#1E5933")
    steel = hex_rgba("#A5B6CC")
    bow_d = hex_rgba("#6B3E1C")
    bow_m = hex_rgba("#A6642D")
    gold = hex_rgba("#F2C84B")
    string = hex_rgba("#E0D9C5")
    gale = hex_rgba("#72FF9F")
    boot = hex_rgba("#241B1E")

    bob = 1 if (row == 0 and col_idx in (1, 2)) or (row == 1 and col_idx in (1, 3)) else 0
    step_l = -3 if (row == 1 and col_idx == 1) else (2 if (row == 1 and col_idx == 3) else 0)
    step_r = 2 if (row == 1 and col_idx == 1) else (-3 if (row == 1 and col_idx == 3) else 0)
    draw_back = -1 if (row == 2 and col_idx == 0) else (2 if (row == 2 and col_idx in (1, 2)) else 1 if row == 2 else 0)
    cx = 28 + draw_back

    # Quiver of fletched arrows on back
    draw_line(f, cx - 10, 16 + bob, cx - 4, 32 + bob, tunic_d, 4)
    draw_line(f, cx - 11, 14 + bob, cx - 8, 19 + bob, gold, 1)
    draw_line(f, cx - 8, 13 + bob, cx - 6, 18 + bob, gold, 1)
    set_px(f, cx - 12, 13 + bob, gale)
    set_px(f, cx - 8, 12 + bob, gale)

    # Agile ranger boots
    fill_rect(f, cx - 6 + step_l, 51, cx - 2 + step_l, 59, boot)
    fill_rect(f, cx + 2 + step_r, 51, cx + 6 + step_r, 59, boot)

    # Forest green hooded cloak tails & leather jerkin
    fill_ellipse(f, cx - 2, 42 + bob, 8.6, 10.2, cape_d)
    fill_rect(f, cx - 9, 31 + bob, cx + 6, 51 + bob, cape_m)
    fill_rect(f, cx - 6, 33 + bob, cx + 3, 49 + bob, cape_h)
    fill_rect(f, cx - 7, 27 + bob, cx + 7, 41 + bob, tunic_m)
    fill_rect(f, cx - 7, 38 + bob, cx + 7, 41 + bob, tunic_d)
    fill_rect(f, cx - 2, 38 + bob, cx + 2, 41 + bob, gold)
    fill_ellipse(f, cx - 7, 29 + bob, 4.2, 3.0, steel)
    fill_rect(f, cx - 8, 25 + bob, cx + 7, 28 + bob, cape_m)
    fill_rect(f, cx - 6, 26 + bob, cx + 6, 28 + bob, gold)

    # Face, crisp eyes, neck shadow & bright golden hair with hunter feather
    fill_ellipse(f, cx + 1, 19 + bob, 5.2, 5.2, skin)
    fill_rect(f, cx - 1, 23 + bob, cx + 3, 25 + bob, skin_s)
    fill_rect(f, cx, 19 + bob, cx + 1, 20 + bob, eye)
    fill_rect(f, cx + 3, 19 + bob, cx + 4, 20 + bob, eye)
    fill_ellipse(f, cx, 13 + bob, 6.6, 5.0, hair_d)
    fill_rect(f, cx - 5, 10 + bob, cx + 5, 15 + bob, hair_m)
    fill_rect(f, cx - 3, 11 + bob, cx + 4, 13 + bob, hair_h)
    draw_line(f, cx + 3, 13 + bob, cx + 7, 17 + bob, hair_h, 2)
    draw_line(f, cx - 4, 11 + bob, cx - 10, 7 + bob, cape_h, 2)

    # Tall Gilded Elven Recurve Bow + wind-tipped arrow
    bow_x = cx + 11
    draw_line(f, bow_x - 3, 15 + bob, bow_x + 4, 24 + bob, bow_d, 3)
    draw_line(f, bow_x + 4, 24 + bob, bow_x + 5, 36 + bob, bow_m, 3)
    draw_line(f, bow_x + 5, 36 + bob, bow_x - 3, 45 + bob, bow_d, 3)
    fill_rect(f, bow_x - 4, 14 + bob, bow_x - 2, 16 + bob, gold)
    fill_rect(f, bow_x - 4, 44 + bob, bow_x - 2, 46 + bob, gold)
    fill_rect(f, bow_x + 3, 28 + bob, bow_x + 6, 32 + bob, gold)

    pull = 6 if (row == 2 and col_idx == 0) else (3 if (row == 2 and col_idx in (1, 2)) else 0)
    draw_line(f, bow_x - 3, 15 + bob, bow_x - 2 - pull, 30 + bob, string, 1)
    draw_line(f, bow_x - 2 - pull, 30 + bob, bow_x - 3, 45 + bob, string, 1)

    if row == 2 and col_idx in (0, 1, 2):
        ax0 = bow_x - 2 - pull
        ax1 = bow_x + 15
        draw_line(f, ax0, 30 + bob, ax1, 30 + bob, gold, 2)
        fill_rect(f, ax1 - 1, 28 + bob, ax1 + 2, 32 + bob, gale)
        set_px(f, ax1 + 3, 30 + bob, steel)
    else:
        draw_line(f, bow_x - 1, 30 + bob, bow_x + 9, 26 + bob, gold, 1)
        set_px(f, bow_x + 10, 26 + bob, gale)

    return add_outline(f, outline)


def build_skill_and_class_icons() -> None:
    """24x24 pixel-art emblems for 4 classes and 12 active skills."""
    outline = hex_rgba("#181520")

    def save_icon(c: np.ndarray, fname: str) -> None:
        c_out = add_outline(c, outline)
        save_rgba(SKILL_DIR / fname, c_out)

    # Class Emblems
    c = np.zeros((24, 24, 4), dtype=np.uint8)
    fill_rect(c, 10, 4, 13, 16, hex_rgba("#D0DCEB"))
    fill_rect(c, 7, 15, 16, 17, hex_rgba("#E0AF42"))
    fill_rect(c, 10, 17, 13, 20, hex_rgba("#7D4E28"))
    save_icon(c, "class_knight.png")

    c = np.zeros((24, 24, 4), dtype=np.uint8)
    draw_line(c, 6, 19, 15, 9, hex_rgba("#7D4E28"), 2)
    fill_ellipse(c, 16, 7, 4.0, 4.0, hex_rgba("#4AE3FF"))
    fill_rect(c, 15, 6, 17, 8, hex_rgba("#DCF9FF"))
    save_icon(c, "class_wizard.png")

    c = np.zeros((24, 24, 4), dtype=np.uint8)
    draw_line(c, 5, 18, 17, 6, hex_rgba("#C8D4E6"), 2)
    draw_line(c, 17, 18, 6, 7, hex_rgba("#9A65FF"), 2)
    save_icon(c, "class_assassin.png")

    c = np.zeros((24, 24, 4), dtype=np.uint8)
    draw_line(c, 9, 4, 15, 12, hex_rgba("#8C5528"), 2)
    draw_line(c, 15, 12, 9, 20, hex_rgba("#8C5528"), 2)
    draw_line(c, 8, 5, 8, 19, hex_rgba("#DDD8C8"), 1)
    draw_line(c, 6, 12, 19, 12, hex_rgba("#FFD64E"), 2)
    save_icon(c, "class_hunter.png")

    # Knight 3 Skills
    c = np.zeros((24, 24, 4), dtype=np.uint8)  # Magnum Break
    fill_ellipse(c, 12, 13, 6.5, 6.0, hex_rgba("#FF6224"))
    fill_ellipse(c, 12, 12, 4.2, 4.2, hex_rgba("#FFCB3D"))
    fill_rect(c, 11, 5, 12, 13, hex_rgba("#FFF5D0"))
    save_icon(c, "magnum_break.png")

    c = np.zeros((24, 24, 4), dtype=np.uint8)  # Shield Charge
    fill_rect(c, 6, 5, 17, 15, hex_rgba("#4A7CE0"))
    fill_rect(c, 8, 14, 15, 19, hex_rgba("#3458A8"))
    fill_rect(c, 10, 7, 13, 17, hex_rgba("#FFE278"))
    save_icon(c, "shield_charge.png")

    c = np.zeros((24, 24, 4), dtype=np.uint8)  # Bowling Bash
    draw_line(c, 4, 19, 19, 4, hex_rgba("#FFD84D"), 3)
    draw_line(c, 4, 5, 19, 19, hex_rgba("#FFF3B8"), 2)
    save_icon(c, "bowling_bash.png")

    # Wizard 3 Skills
    c = np.zeros((24, 24, 4), dtype=np.uint8)  # Fireball
    fill_ellipse(c, 13, 12, 6.2, 6.2, hex_rgba("#FF4818"))
    fill_ellipse(c, 14, 12, 4.0, 4.0, hex_rgba("#FFC436"))
    fill_rect(c, 5, 10, 9, 14, hex_rgba("#FF8C2E"))
    save_icon(c, "fireball.png")

    c = np.zeros((24, 24, 4), dtype=np.uint8)  # Frost Nova
    draw_line(c, 12, 4, 12, 20, hex_rgba("#7AF0FF"), 2)
    draw_line(c, 5, 8, 19, 16, hex_rgba("#7AF0FF"), 2)
    draw_line(c, 19, 8, 5, 16, hex_rgba("#D6FCFF"), 2)
    save_icon(c, "frost_nova.png")

    c = np.zeros((24, 24, 4), dtype=np.uint8)  # Meteor Storm
    draw_line(c, 5, 5, 16, 16, hex_rgba("#FF5E20"), 3)
    fill_ellipse(c, 16, 16, 4.2, 4.2, hex_rgba("#FFB838"))
    fill_rect(c, 14, 14, 17, 17, hex_rgba("#FFF0B0"))
    save_icon(c, "meteor_storm.png")

    # Assassin 3 Skills
    c = np.zeros((24, 24, 4), dtype=np.uint8)  # Sonic Blow
    draw_line(c, 5, 8, 19, 6, hex_rgba("#C89EFF"), 2)
    draw_line(c, 5, 13, 19, 11, hex_rgba("#E8D6FF"), 2)
    draw_line(c, 5, 18, 19, 16, hex_rgba("#9A65FF"), 2)
    save_icon(c, "sonic_blow.png")

    c = np.zeros((24, 24, 4), dtype=np.uint8)  # Venom Mist
    fill_rect(c, 10, 4, 13, 7, hex_rgba("#8C6239"))
    fill_ellipse(c, 12, 14, 5.5, 5.5, hex_rgba("#3CD458"))
    fill_ellipse(c, 13, 13, 2.5, 2.5, hex_rgba("#A8FF96"))
    save_icon(c, "venom_mist.png")

    c = np.zeros((24, 24, 4), dtype=np.uint8)  # Shadow Cross
    draw_line(c, 5, 5, 19, 19, hex_rgba("#8A3DFF"), 3)
    draw_line(c, 19, 5, 5, 19, hex_rgba("#DFB8FF"), 3)
    save_icon(c, "shadow_cross.png")

    # Hunter 3 Skills
    c = np.zeros((24, 24, 4), dtype=np.uint8)  # Fan of Arrows
    draw_line(c, 5, 14, 18, 6, hex_rgba("#FFD64E"), 2)
    draw_line(c, 5, 12, 19, 12, hex_rgba("#FFE88A"), 2)
    draw_line(c, 5, 10, 18, 18, hex_rgba("#FFD64E"), 2)
    save_icon(c, "fan_of_arrows.png")

    c = np.zeros((24, 24, 4), dtype=np.uint8)  # Blast Trap
    fill_ellipse(c, 12, 14, 6.2, 4.2, hex_rgba("#5C6878"))
    fill_ellipse(c, 12, 13, 3.0, 2.2, hex_rgba("#FF9E2C"))
    save_icon(c, "blast_trap.png")

    c = np.zeros((24, 24, 4), dtype=np.uint8)  # Arrow Shower / Falcon
    draw_line(c, 8, 4, 5, 16, hex_rgba("#FFE272"), 2)
    draw_line(c, 13, 5, 10, 18, hex_rgba("#FFF5B8"), 2)
    draw_line(c, 18, 4, 15, 16, hex_rgba("#FFE272"), 2)
    fill_rect(c, 5, 18, 19, 20, hex_rgba("#54D2FF"))
    save_icon(c, "arrow_shower.png")


def draw_raider_frame(row: int, col_idx: int) -> np.ndarray:
    """48x48 sleek hunched Shadow Raider with plum-charcoal outline & glowing eyes."""
    f = np.zeros((48, 48, 4), dtype=np.uint8)
    outline = hex_rgba("#1A1421")
    cloak_d = hex_rgba("#211C2E")
    cloak_m = hex_rgba("#322945")
    cloak_h = hex_rgba("#4A3D63")
    bone_d = hex_rgba("#7E746A")
    bone_l = hex_rgba("#BFB5A6")
    eye_red = hex_rgba("#FF2E3C")
    eye_hot = hex_rgba("#FFA2A4")
    axe_w = hex_rgba("#523420")
    axe_s = hex_rgba("#7C8594")
    axe_h = hex_rgba("#B6C0D0")

    bob = 1 if (row == 0 and col_idx in (1, 2)) or (row == 1 and col_idx in (1, 3)) else 0
    step = 2 if (row == 1 and col_idx == 1) else (-2 if (row == 1 and col_idx == 3) else 0)
    lunge = 3 if (row == 2 and col_idx in (1, 2)) else 0
    cx = 23 + lunge

    fill_rect(f, cx - 4 + step, 42, cx - 2 + step, 46, cloak_d)
    fill_rect(f, cx + 1 - step, 42, cx + 3 - step, 46, cloak_d)

    fill_ellipse(f, cx, 33 + bob, 6.8, 8.6, cloak_d)
    fill_rect(f, cx - 5, 25 + bob, cx + 5, 39 + bob, cloak_m)
    fill_rect(f, cx - 3, 24 + bob, cx + 3, 30 + bob, cloak_h)
    fill_rect(f, cx - 6, 38 + bob, cx - 4, 42 + bob, cloak_d)
    fill_rect(f, cx + 4, 38 + bob, cx + 6, 42 + bob, cloak_d)

    fill_rect(f, cx - 7, 22 + bob, cx - 4, 25 + bob, bone_d)
    fill_rect(f, cx + 4, 22 + bob, cx + 7, 25 + bob, bone_d)

    fill_ellipse(f, cx + 1, 16 + bob, 5.2, 5.0, cloak_d)
    fill_ellipse(f, cx + 1, 17 + bob, 3.8, 3.6, bone_d)
    fill_rect(f, cx - 2, 14 + bob, cx + 3, 17 + bob, bone_l)
    fill_rect(f, cx - 3, 11 + bob, cx + 5, 15 + bob, cloak_m)

    draw_line(f, cx - 3, 12 + bob, cx - 7, 6 + bob, bone_d, 1)
    draw_line(f, cx + 3, 12 + bob, cx + 8, 6 + bob, bone_l, 1)

    f[16 + bob, cx] = eye_red
    f[16 + bob, cx + 3] = eye_red
    f[16 + bob, cx + 1] = eye_hot

    if row == 2 and col_idx in (1, 2):
        draw_line(f, cx + 5, 26 + bob, cx + 17, 23 + bob, axe_w, 2)
        fill_rect(f, cx + 14, 18 + bob, cx + 19, 26 + bob, axe_s)
        fill_rect(f, cx + 17, 19 + bob, cx + 20, 25 + bob, axe_h)
    else:
        draw_line(f, cx + 5, 28 + bob, cx + 12, 15 + bob, axe_w, 2)
        fill_rect(f, cx + 11, 12 + bob, cx + 16, 19 + bob, axe_s)
        fill_rect(f, cx + 14, 13 + bob, cx + 17, 18 + bob, axe_h)

    return add_outline(f, outline)


def draw_villager_frame(col_idx: int) -> np.ndarray:
    """48x48 sleek crimson-hooded campfire archer/companion."""
    f = np.zeros((48, 48, 4), dtype=np.uint8)
    outline = hex_rgba("#1E171E")
    red_d = hex_rgba("#6E1E24")
    red_m = hex_rgba("#992B30")
    red_h = hex_rgba("#C2423D")
    tunic = hex_rgba("#38312B")
    skin = hex_rgba("#D1A07A")
    wood = hex_rgba("#6B4628")
    bob = 1 if col_idx in (1, 2) else 0
    cx = 23

    fill_rect(f, cx - 3, 42, cx - 1, 46, tunic)
    fill_rect(f, cx + 1, 42, cx + 3, 46, tunic)
    fill_ellipse(f, cx, 33 + bob, 6.0, 8.0, red_d)
    fill_rect(f, cx - 5, 24 + bob, cx + 5, 39 + bob, red_m)
    fill_rect(f, cx - 3, 24 + bob, cx + 3, 33 + bob, tunic)
    fill_ellipse(f, cx, 16 + bob, 5.0, 4.8, red_m)
    fill_rect(f, cx - 2, 12 + bob, cx + 2, 14 + bob, red_h)
    fill_rect(f, cx - 1, 16 + bob, cx + 3, 20 + bob, skin)
    f[17 + bob, cx + 2] = hex_rgba("#241914")
    draw_line(f, cx - 6, 15 + bob, cx - 8, 27 + bob, wood, 1)
    draw_line(f, cx - 8, 27 + bob, cx - 6, 36 + bob, wood, 1)
    return add_outline(f, outline)


def draw_worker_64_frame(row: int, col_idx: int) -> np.ndarray:
    """64x64 Animated Worker/Pawn: Row0=Idle, Row1=Walk, Row2=Chop/Mine/Hammer, Row3=Carry, Row4=Fishing."""
    f = np.zeros((64, 64, 4), dtype=np.uint8)
    outline = hex_rgba("#181320")
    tunic_d = hex_rgba("#2B4A8A")
    tunic_m = hex_rgba("#406CC2")
    apron_d = hex_rgba("#754B2B")
    apron_m = hex_rgba("#A87346")
    hat_d = hex_rgba("#6E4826")
    hat_h = hex_rgba("#BA854C")
    skin = hex_rgba("#F2C9A8")
    eye = hex_rgba("#1E1926")
    wood = hex_rgba("#7D4E2A")
    steel = hex_rgba("#B4C4D8")
    crate = hex_rgba("#C48A45")
    crate_d = hex_rgba("#8A5B26")
    bobber = hex_rgba("#FF4A4A")
    water = hex_rgba("#7EE8FF")
    boot = hex_rgba("#22181E")

    bob = 1 if (row in (0, 1, 3) and col_idx in (1, 3)) or (row == 2 and col_idx in (1, 2)) else 0
    step_l = -3 if (row in (1, 3) and col_idx == 1) else (2 if (row in (1, 3) and col_idx == 3) else 0)
    step_r = 2 if (row in (1, 3) and col_idx == 1) else (-3 if (row in (1, 3) and col_idx == 3) else 0)
    cx = 29

    # Legs & boots
    fill_rect(f, cx - 6 + step_l, 50, cx - 2 + step_l, 59, boot)
    fill_rect(f, cx + 2 + step_r, 50, cx + 6 + step_r, 59, boot)

    # Peasant tunic + leather work apron + belt
    fill_rect(f, cx - 7, 30 + bob, cx + 7, 49 + bob, tunic_d)
    fill_rect(f, cx - 6, 31 + bob, cx + 6, 47 + bob, tunic_m)
    fill_rect(f, cx - 5, 34 + bob, cx + 5, 49 + bob, apron_d)
    fill_rect(f, cx - 4, 35 + bob, cx + 4, 48 + bob, apron_m)
    fill_rect(f, cx - 7, 42 + bob, cx + 7, 44 + bob, hat_d)

    # Head & cloth peasant cap
    fill_ellipse(f, cx, 23 + bob, 5.4, 5.2, skin)
    fill_rect(f, cx, 22 + bob, cx + 1, 24 + bob, eye)
    fill_rect(f, cx + 3, 22 + bob, cx + 4, 24 + bob, eye)
    fill_ellipse(f, cx, 17 + bob, 6.2, 4.2, hat_d)
    fill_rect(f, cx - 5, 14 + bob, cx + 5, 18 + bob, hat_h)
    fill_rect(f, cx - 2, 17 + bob, cx + 7, 19 + bob, hat_d)

    if row == 2:
        # Chopping / Mining / Hammering overhead -> downstrike
        if col_idx == 0:
            draw_line(f, cx + 5, 30 + bob, cx - 2, 11 + bob, wood, 3)
            fill_rect(f, cx - 6, 9 + bob, cx + 2, 13 + bob, steel)
        elif col_idx in (1, 2):
            draw_line(f, cx + 5, 33 + bob, cx + 20, 39 + bob, wood, 3)
            fill_rect(f, cx + 18, 36 + bob, cx + 23, 42 + bob, steel)
            set_px(f, cx + 24, 42 + bob, hat_h)
        else:
            draw_line(f, cx + 6, 34 + bob, cx + 14, 24 + bob, wood, 2)
            fill_rect(f, cx + 13, 21 + bob, cx + 17, 25 + bob, steel)
    elif row == 3:
        # Carrying resource crate overhead with outstretched sleeved arms
        fill_rect(f, cx - 9, 4 + bob, cx + 9, 14 + bob, crate_d)
        fill_rect(f, cx - 8, 5 + bob, cx + 8, 13 + bob, crate)
        draw_line(f, cx - 8, 9 + bob, cx + 8, 9 + bob, hat_d, 1)
        fill_rect(f, cx - 9, 17 + bob, cx - 7, 30 + bob, tunic_m)
        fill_rect(f, cx + 7, 17 + bob, cx + 9, 30 + bob, tunic_m)
        fill_rect(f, cx - 9, 14 + bob, cx - 7, 17 + bob, skin)
        fill_rect(f, cx + 7, 14 + bob, cx + 9, 17 + bob, skin)
    elif row == 4:
        # Lake Fishing with long rod & dipping red bobber
        dip = 2 if col_idx in (1, 2) else 0
        draw_line(f, cx + 4, 34 + bob, cx + 24, 15 + dip + bob, wood, 2)
        draw_line(f, cx + 24, 15 + dip + bob, cx + 27, 36 + dip * 2 + bob, hex_rgba("#D8E6F2"), 1)
        fill_rect(f, cx + 26, 36 + dip * 2 + bob, cx + 28, 39 + dip * 2 + bob, bobber)
        fill_rect(f, cx + 24, 41 + bob, cx + 30, 42 + bob, water)
    else:
        # Idle / Walk holding work axe at side
        draw_line(f, cx + 6, 38 + bob, cx + 11, 24 + bob, wood, 2)
        fill_rect(f, cx + 9, 21 + bob, cx + 14, 26 + bob, steel)

    return add_outline(f, outline)


def draw_swordsman_64_frame(row: int, col_idx: int) -> np.ndarray:
    """64x64 Kingdom Footman Swordsman with kettle helm, blue tabard, shield & broadsword."""
    f = np.zeros((64, 64, 4), dtype=np.uint8)
    outline = hex_rgba("#181320")
    steel_d = hex_rgba("#4C5A70")
    steel_m = hex_rgba("#7D8FA8")
    steel_h = hex_rgba("#CEE0F7")
    blue_d = hex_rgba("#1C3870")
    blue_m = hex_rgba("#3060B8")
    gold = hex_rgba("#EBB844")
    skin = hex_rgba("#F2C9A8")
    eye = hex_rgba("#181524")
    boot = hex_rgba("#211A1E")

    bob = 1 if (row == 0 and col_idx in (1, 2)) or (row == 1 and col_idx in (1, 3)) else 0
    step_l = -3 if (row == 1 and col_idx == 1) else (2 if (row == 1 and col_idx == 3) else 0)
    step_r = 2 if (row == 1 and col_idx == 1) else (-3 if (row == 1 and col_idx == 3) else 0)
    lunge = 3 if (row == 2 and col_idx in (1, 2)) else 0
    cx = 28 + lunge

    fill_rect(f, cx - 6 + step_l, 50, cx - 2 + step_l, 59, boot)
    fill_rect(f, cx + 2 + step_r, 50, cx + 6 + step_r, 59, boot)

    # Blue tabard & chainmail body
    fill_rect(f, cx - 7, 29 + bob, cx + 7, 48 + bob, blue_d)
    fill_rect(f, cx - 6, 30 + bob, cx + 6, 46 + bob, blue_m)
    fill_rect(f, cx - 6, 39 + bob, cx + 6, 42 + bob, gold)
    fill_ellipse(f, cx - 7, 29 + bob, 4.0, 3.0, steel_m)
    fill_ellipse(f, cx + 7, 29 + bob, 4.0, 3.0, steel_h)

    # Heater shield on left
    fill_rect(f, cx - 13, 30 + bob, cx - 5, 44 + bob, steel_d)
    fill_rect(f, cx - 12, 31 + bob, cx - 6, 42 + bob, blue_m)
    fill_rect(f, cx - 10, 34 + bob, cx - 8, 39 + bob, gold)

    # Face & Steel Kettle Helmet
    fill_ellipse(f, cx + 1, 21 + bob, 5.0, 5.0, skin)
    fill_rect(f, cx + 1, 21 + bob, cx + 2, 22 + bob, eye)
    fill_rect(f, cx + 4, 21 + bob, cx + 5, 22 + bob, eye)
    fill_ellipse(f, cx, 15 + bob, 8.8, 3.8, steel_d)
    fill_ellipse(f, cx, 14 + bob, 6.2, 4.5, steel_m)
    fill_rect(f, cx - 4, 11 + bob, cx + 4, 14 + bob, steel_h)

    # Broadsword
    if row == 2:
        if col_idx == 0:
            draw_line(f, cx + 5, 31 + bob, cx - 4, 12 + bob, steel_m, 3)
        elif col_idx in (1, 2):
            draw_line(f, cx + 6, 33 + bob, cx + 25, 33 + bob, steel_h, 3)
            fill_rect(f, cx + 5, 30 + bob, cx + 8, 36 + bob, gold)
        else:
            draw_line(f, cx + 6, 35 + bob, cx + 20, 47 + bob, steel_m, 3)
    else:
        draw_line(f, cx + 6, 33 + bob, cx + 17, 17 + bob, steel_h, 3)
        fill_rect(f, cx + 4, 31 + bob, cx + 8, 34 + bob, gold)

    return add_outline(f, outline)


def draw_archer_64_frame(row: int, col_idx: int) -> np.ndarray:
    """64x64 Allied Kingdom Ranger Archer with cobalt-emerald hood, quiver & recurve bow."""
    f = np.zeros((64, 64, 4), dtype=np.uint8)
    outline = hex_rgba("#181320")
    cloak_d = hex_rgba("#1E453B")
    cloak_m = hex_rgba("#2E6E5E")
    cloak_h = hex_rgba("#4CA688")
    tunic_d = hex_rgba("#2B3D6B")
    tunic_m = hex_rgba("#4460A8")
    skin = hex_rgba("#F2C9A8")
    eye = hex_rgba("#1E1926")
    wood = hex_rgba("#8A542B")
    gold = hex_rgba("#F2C448")
    string = hex_rgba("#EAE4D0")
    boot = hex_rgba("#22181E")

    bob = 1 if (row == 0 and col_idx in (1, 2)) or (row == 1 and col_idx in (1, 3)) else 0
    step_l = -3 if (row == 1 and col_idx == 1) else (2 if (row == 1 and col_idx == 3) else 0)
    step_r = 2 if (row == 1 and col_idx == 1) else (-3 if (row == 1 and col_idx == 3) else 0)
    cx = 28

    # Quiver behind shoulder
    draw_line(f, cx - 9, 17 + bob, cx - 3, 33 + bob, wood, 3)
    set_px(f, cx - 10, 15 + bob, gold)
    set_px(f, cx - 7, 14 + bob, gold)

    fill_rect(f, cx - 6 + step_l, 50, cx - 2 + step_l, 59, boot)
    fill_rect(f, cx + 2 + step_r, 50, cx + 6 + step_r, 59, boot)

    # Ranger cape + cobalt tunic
    fill_ellipse(f, cx - 2, 41 + bob, 7.8, 10.0, cloak_d)
    fill_rect(f, cx - 7, 29 + bob, cx + 6, 48 + bob, cloak_m)
    fill_rect(f, cx - 5, 30 + bob, cx + 5, 42 + bob, tunic_m)
    fill_rect(f, cx - 6, 39 + bob, cx + 6, 41 + bob, tunic_d)
    fill_rect(f, cx - 1, 39 + bob, cx + 1, 41 + bob, gold)

    # Hooded ranger head
    fill_ellipse(f, cx, 18 + bob, 6.2, 6.0, cloak_m)
    fill_rect(f, cx - 3, 13 + bob, cx + 2, 16 + bob, cloak_h)
    fill_ellipse(f, cx + 2, 19 + bob, 4.2, 4.2, skin)
    fill_rect(f, cx + 2, 18 + bob, cx + 3, 20 + bob, eye)
    fill_rect(f, cx + 4, 18 + bob, cx + 5, 20 + bob, eye)

    # Longbow + drawn arrow on row == 2
    bow_x = cx + 10
    draw_line(f, bow_x - 3, 16 + bob, bow_x + 4, 28 + bob, wood, 3)
    draw_line(f, bow_x + 4, 28 + bob, bow_x - 3, 43 + bob, wood, 3)
    pull = 5 if (row == 2 and col_idx in (0, 1)) else 0
    draw_line(f, bow_x - 3, 16 + bob, bow_x - 3 - pull, 29 + bob, string, 1)
    draw_line(f, bow_x - 3 - pull, 29 + bob, bow_x - 3, 43 + bob, string, 1)
    if row == 2 and col_idx in (0, 1, 2):
        draw_line(f, bow_x - 2 - pull, 29 + bob, bow_x + 14, 29 + bob, gold, 2)

    return add_outline(f, outline)


def draw_archer_guard_frame(row: int, col_idx: int) -> np.ndarray:
    """48x48 Allied Guard Archer with steel pauldron, crimson cloak & recurve bow."""
    f = np.zeros((48, 48, 4), dtype=np.uint8)
    outline = hex_rgba("#1A1520")
    cloak_d = hex_rgba("#6E1E24")
    cloak_m = hex_rgba("#9E2D33")
    cloak_h = hex_rgba("#C74742")
    steel_d = hex_rgba("#526072")
    steel_l = hex_rgba("#9FB0C4")
    skin = hex_rgba("#D6A680")
    wood = hex_rgba("#7A4D28")
    string_c = hex_rgba("#E8E2D0")

    bob = 1 if (row == 0 and col_idx in (1, 2)) or (row == 1 and col_idx in (1, 3)) else 0
    step = 2 if (row == 1 and col_idx == 1) else (-2 if (row == 1 and col_idx == 3) else 0)
    cx = 22

    fill_rect(f, cx - 3 + step, 42, cx - 1 + step, 46, steel_d)
    fill_rect(f, cx + 1 - step, 42, cx + 3 - step, 46, steel_d)
    fill_ellipse(f, cx, 33 + bob, 6.2, 8.2, cloak_d)
    fill_rect(f, cx - 5, 24 + bob, cx + 5, 39 + bob, cloak_m)
    fill_rect(f, cx - 4, 24 + bob, cx + 4, 31 + bob, steel_d)
    fill_rect(f, cx - 6, 22 + bob, cx - 3, 25 + bob, steel_l)
    fill_rect(f, cx + 3, 22 + bob, cx + 6, 25 + bob, steel_l)

    fill_rect(f, cx - 3, 19 + bob, cx + 3, 24 + bob, cloak_d)
    fill_ellipse(f, cx, 17 + bob, 5.2, 4.9, cloak_m)
    fill_rect(f, cx - 2, 13 + bob, cx + 2, 15 + bob, cloak_h)
    fill_rect(f, cx, 17 + bob, cx + 3, 21 + bob, skin)
    f[18 + bob, cx + 2] = hex_rgba("#221712")

    # Bow forward + arrow draw on attack row
    draw_line(f, cx + 7, 17 + bob, cx + 10, 25 + bob, wood, 1)
    draw_line(f, cx + 10, 25 + bob, cx + 7, 33 + bob, wood, 1)
    draw_line(f, cx + 6, 17 + bob, cx + 6, 33 + bob, string_c, 1)
    if row == 2:
        draw_p = 3 if col_idx in (1, 2) else 1
        draw_line(f, cx + 3 - draw_p, 25 + bob, cx + 14 - draw_p, 25 + bob, hex_rgba("#E0CFA8"), 1)
        f[25 + bob, cx + 15 - draw_p] = steel_l
    return add_outline(f, outline)


def draw_imp_frame(row: int, col_idx: int) -> np.ndarray:
    """48x48 nimble low-profile Shadow Imp swarmer with glowing amber eyes & claws."""
    f = np.zeros((48, 48, 4), dtype=np.uint8)
    outline = hex_rgba("#16101C")
    body_d = hex_rgba("#1F192E")
    body_m = hex_rgba("#34284E")
    body_h = hex_rgba("#4F3B73")
    horn = hex_rgba("#9988A6")
    eye = hex_rgba("#FF8C24")
    claw = hex_rgba("#C2B8D4")

    hop = -2 if (row == 1 and col_idx in (1, 3)) else (1 if col_idx == 2 else 0)
    lunge = 3 if (row == 2 and col_idx in (1, 2)) else 0
    cx = 23 + lunge

    fill_rect(f, cx - 4, 42 + min(0, hop), cx - 2, 46, body_d)
    fill_rect(f, cx + 2, 42 + min(0, hop), cx + 4, 46, body_d)
    fill_ellipse(f, cx, 35 + hop, 5.8, 6.5, body_d)
    fill_ellipse(f, cx + 1, 33 + hop, 4.6, 5.2, body_m)
    fill_ellipse(f, cx + 2, 24 + hop, 4.8, 4.5, body_m)
    fill_rect(f, cx, 20 + hop, cx + 3, 23 + hop, body_h)

    draw_line(f, cx - 1, 20 + hop, cx - 5, 14 + hop, horn, 1)
    draw_line(f, cx + 4, 20 + hop, cx + 9, 14 + hop, horn, 1)
    f[24 + hop, cx + 1] = eye
    f[24 + hop, cx + 4] = eye
    if row == 2 and col_idx in (1, 2):
        draw_line(f, cx + 6, 30 + hop, cx + 14, 29 + hop, claw, 1)
        draw_line(f, cx + 6, 33 + hop, cx + 13, 35 + hop, claw, 1)
    else:
        draw_line(f, cx + 5, 32 + hop, cx + 10, 35 + hop, claw, 1)
    return add_outline(f, outline)


def draw_brute_frame(row: int, col_idx: int) -> np.ndarray:
    """48x48 bulky Ironclad Siege Brute with wide pauldrons & heavy siege maul."""
    f = np.zeros((48, 48, 4), dtype=np.uint8)
    outline = hex_rgba("#16131D")
    armor_d = hex_rgba("#2D2B38")
    armor_m = hex_rgba("#4A485C")
    armor_h = hex_rgba("#76798F")
    cloth = hex_rgba("#5C262C")
    horn = hex_rgba("#CEC2AE")
    eye = hex_rgba("#FF4838")
    wood = hex_rgba("#593922")

    bob = 1 if (row == 0 and col_idx in (1, 2)) or (row == 1 and col_idx in (1, 3)) else 0
    step = 2 if (row == 1 and col_idx == 1) else (-2 if (row == 1 and col_idx == 3) else 0)
    cx = 23 + (2 if (row == 2 and col_idx in (1, 2)) else 0)

    fill_rect(f, cx - 6 + step, 41, cx - 2 + step, 46, armor_d)
    fill_rect(f, cx + 2 - step, 41, cx + 6 - step, 46, armor_d)
    fill_ellipse(f, cx, 30 + bob, 9.5, 11.2, armor_d)
    fill_rect(f, cx - 8, 22 + bob, cx + 8, 37 + bob, armor_m)
    fill_rect(f, cx - 5, 29 + bob, cx + 5, 38 + bob, cloth)

    # Massive spiked pauldrons
    fill_ellipse(f, cx - 8, 22 + bob, 4.2, 3.6, armor_h)
    fill_ellipse(f, cx + 8, 22 + bob, 4.2, 3.6, armor_h)
    fill_rect(f, cx - 9, 17 + bob, cx - 8, 19 + bob, horn)
    fill_rect(f, cx + 8, 17 + bob, cx + 9, 19 + bob, horn)

    # Iron helm
    fill_ellipse(f, cx + 1, 14 + bob, 5.2, 4.8, armor_m)
    fill_rect(f, cx - 2, 10 + bob, cx + 3, 12 + bob, armor_h)
    draw_line(f, cx - 4, 12 + bob, cx - 7, 7 + bob, horn, 1)
    draw_line(f, cx + 5, 12 + bob, cx + 8, 7 + bob, horn, 1)
    f[15 + bob, cx] = eye
    f[15 + bob, cx + 3] = eye

    # Giant maul
    if row == 2 and col_idx in (1, 2):
        draw_line(f, cx + 7, 25 + bob, cx + 18, 30 + bob, wood, 2)
        fill_rect(f, cx + 15, 24 + bob, cx + 22, 34 + bob, armor_h)
    else:
        draw_line(f, cx + 7, 26 + bob, cx + 14, 13 + bob, wood, 2)
        fill_rect(f, cx + 11, 8 + bob, cx + 19, 16 + bob, armor_h)
    return add_outline(f, outline)


def draw_cursed_mage_frame(row: int, col_idx: int) -> np.ndarray:
    """48x48 Cursed Necro-Archer / Mage with crimson-magenta arcane staff."""
    f = np.zeros((48, 48, 4), dtype=np.uint8)
    outline = hex_rgba("#1B1222")
    robe_d = hex_rgba("#2D1836")
    robe_m = hex_rgba("#4C2459")
    robe_h = hex_rgba("#763785")
    gold = hex_rgba("#C7983E")
    eye = hex_rgba("#FF3E88")
    orb_c = hex_rgba("#FF549A") if (row == 2 and col_idx in (1, 2)) else hex_rgba("#CC2E6E")
    orb_h = hex_rgba("#FFD6EC")

    bob = 1 if col_idx in (1, 2) else 0
    cx = 23
    fill_ellipse(f, cx, 33 + bob, 6.5, 9.2, robe_d)
    fill_rect(f, cx - 5, 24 + bob, cx + 5, 42 + bob, robe_m)
    fill_rect(f, cx - 2, 24 + bob, cx + 2, 34 + bob, gold)
    fill_rect(f, cx - 4, 19 + bob, cx + 4, 24 + bob, robe_d)
    fill_ellipse(f, cx, 17 + bob, 5.4, 5.2, robe_d)
    fill_rect(f, cx - 3, 12 + bob, cx + 3, 15 + bob, robe_h)
    fill_rect(f, cx - 1, 16 + bob, cx + 3, 19 + bob, hex_rgba("#0D0712"))
    f[17 + bob, cx] = eye
    f[17 + bob, cx + 2] = eye

    # Arcane staff
    sx = cx + 8 + (2 if (row == 2 and col_idx in (1, 2)) else 0)
    draw_line(f, sx, 13 + bob, sx, 43, hex_rgba("#4B3124"), 2)
    fill_rect(f, sx - 2, 8 + bob, sx + 2, 13 + bob, orb_c)
    fill_rect(f, sx - 1, 9 + bob, sx + 1, 11 + bob, orb_h)
    return add_outline(f, outline)


def draw_warden_boss_frame(row: int, col_idx: int) -> np.ndarray:
    """64x64 imposing Night Warden Mini-Boss with cyan-runed crown & greatsword."""
    f = np.zeros((64, 64, 4), dtype=np.uint8)
    outline = hex_rgba("#12101A")
    cape_d = hex_rgba("#1B182E")
    armor_d = hex_rgba("#272B40")
    armor_m = hex_rgba("#424C6B")
    armor_h = hex_rgba("#7183AB")
    rune_b = hex_rgba("#38B6FF")
    rune_h = hex_rgba("#B3EEFF")
    eye = hex_rgba("#FF3456")

    bob = 1 if (row == 0 and col_idx in (1, 2)) or (row == 1 and col_idx in (1, 3)) else 0
    step = 2 if (row == 1 and col_idx == 1) else (-2 if (row == 1 and col_idx == 3) else 0)
    cx = 31 + (3 if (row == 2 and col_idx in (1, 2)) else 0)

    fill_rect(f, cx - 7 + step, 54, cx - 2 + step, 61, cape_d)
    fill_rect(f, cx + 2 - step, 54, cx + 7 - step, 61, cape_d)

    # Flowing cape & heavy torso
    fill_ellipse(f, cx, 40 + bob, 13.0, 14.5, cape_d)
    fill_rect(f, cx - 10, 28 + bob, cx + 10, 52 + bob, armor_d)
    fill_rect(f, cx - 7, 29 + bob, cx + 7, 46 + bob, armor_m)
    fill_rect(f, cx - 2, 32 + bob, cx + 2, 41 + bob, rune_b)
    fill_rect(f, cx - 1, 34 + bob, cx + 1, 39 + bob, rune_h)

    # Horned pauldrons
    fill_ellipse(f, cx - 11, 28 + bob, 5.5, 4.5, armor_h)
    fill_ellipse(f, cx + 11, 28 + bob, 5.5, 4.5, armor_h)

    # Crowned void helm connected smoothly to torso
    fill_rect(f, cx - 5, 22 + bob, cx + 5, 28 + bob, armor_d)
    fill_ellipse(f, cx + 1, 19 + bob, 7.2, 6.8, armor_d)
    fill_rect(f, cx - 4, 14 + bob, cx + 5, 18 + bob, armor_h)
    draw_line(f, cx - 6, 15 + bob, cx - 11, 7 + bob, rune_b, 2)
    draw_line(f, cx + 7, 15 + bob, cx + 12, 7 + bob, rune_b, 2)
    fill_rect(f, cx, 11 + bob, cx + 1, 15 + bob, rune_h)
    fill_rect(f, cx - 2, 18 + bob, cx + 4, 23 + bob, hex_rgba("#09060E"))
    f[20 + bob, cx - 1] = eye
    f[20 + bob, cx + 3] = eye

    # Greatsword
    if row == 2 and col_idx in (1, 2):
        draw_line(f, cx + 8, 33 + bob, cx + 28, 37 + bob, armor_h, 3)
        draw_line(f, cx + 10, 33 + bob, cx + 27, 36 + bob, rune_h, 1)
    else:
        draw_line(f, cx + 9, 34 + bob, cx + 21, 12 + bob, armor_h, 3)
        draw_line(f, cx + 10, 32 + bob, cx + 21, 13 + bob, rune_b, 1)
    return add_outline(f, outline)


def build_relic_icons() -> None:
    """10 crisp 24x24 pixel-art RPG relic icons matching Runehold's right-side bar."""
    outline = hex_rgba("#12101A")

    def finish(img: np.ndarray, name: str) -> None:
        save_rgba(RELIC_DIR / name, add_outline(img, outline))

    # 1. Vampiric Fang
    c = np.zeros((24, 24, 4), dtype=np.uint8)
    draw_line(c, 7, 5, 10, 17, hex_rgba("#EDE6DB"), 3)
    draw_line(c, 15, 5, 12, 17, hex_rgba("#EDE6DB"), 3)
    fill_rect(c, 6, 4, 17, 7, hex_rgba("#7E1E2B"))
    fill_rect(c, 10, 16, 12, 20, hex_rgba("#D62839"))
    finish(c, "vampiric_fang.png")

    # 2. Storm Sigil
    c = np.zeros((24, 24, 4), dtype=np.uint8)
    fill_ellipse(c, 12, 12, 8.2, 8.2, hex_rgba("#1E3A5F"))
    draw_line(c, 14, 4, 9, 12, hex_rgba("#4CC8FF"), 3)
    draw_line(c, 9, 12, 14, 12, hex_rgba("#9EEBFF"), 2)
    draw_line(c, 14, 12, 9, 20, hex_rgba("#4CC8FF"), 3)
    finish(c, "storm_sigil.png")

    # 3. Haste Charm
    c = np.zeros((24, 24, 4), dtype=np.uint8)
    draw_line(c, 5, 17, 17, 5, hex_rgba("#4BD9B8"), 3)
    draw_line(c, 8, 6, 18, 6, hex_rgba("#A8FFEA"), 2)
    fill_rect(c, 10, 10, 14, 14, hex_rgba("#E0A838"))
    finish(c, "haste_charm.png")

    # 4. Ironbark Resin
    c = np.zeros((24, 24, 4), dtype=np.uint8)
    fill_ellipse(c, 12, 12, 7.5, 8.5, hex_rgba("#523420"))
    fill_rect(c, 7, 6, 16, 17, hex_rgba("#6E482C"))
    fill_ellipse(c, 12, 13, 4.0, 4.5, hex_rgba("#E88A24"))
    fill_rect(c, 11, 11, 13, 13, hex_rgba("#FFCC5E"))
    finish(c, "ironbark_resin.png")

    # 5. Merchant's Pouch
    c = np.zeros((24, 24, 4), dtype=np.uint8)
    fill_ellipse(c, 12, 14, 7.0, 6.2, hex_rgba("#7A4A28"))
    fill_rect(c, 9, 5, 14, 9, hex_rgba("#965E36"))
    fill_rect(c, 8, 8, 15, 9, hex_rgba("#E0B23D"))
    fill_ellipse(c, 12, 15, 3.0, 3.0, hex_rgba("#FFD94A"))
    finish(c, "merchants_pouch.png")

    # 6. Executioner's Edge
    c = np.zeros((24, 24, 4), dtype=np.uint8)
    draw_line(c, 5, 19, 17, 5, hex_rgba("#9BA9BD"), 3)
    draw_line(c, 7, 17, 18, 5, hex_rgba("#DCE6F2"), 1)
    fill_rect(c, 7, 13, 11, 16, hex_rgba("#BA3636"))
    draw_line(c, 4, 15, 9, 20, hex_rgba("#C7983E"), 2)
    finish(c, "executioners_edge.png")

    # 7. Ember Heart
    c = np.zeros((24, 24, 4), dtype=np.uint8)
    fill_ellipse(c, 9, 9, 4.5, 4.5, hex_rgba("#D63218"))
    fill_ellipse(c, 15, 9, 4.5, 4.5, hex_rgba("#D63218"))
    draw_line(c, 6, 11, 12, 20, hex_rgba("#F25E1C"), 4)
    draw_line(c, 17, 11, 12, 20, hex_rgba("#F25E1C"), 4)
    fill_rect(c, 10, 9, 13, 13, hex_rgba("#FFBE38"))
    finish(c, "ember_heart.png")

    # 8. Windstride Boots
    c = np.zeros((24, 24, 4), dtype=np.uint8)
    fill_rect(c, 8, 6, 13, 16, hex_rgba("#4675B8"))
    fill_rect(c, 8, 15, 18, 19, hex_rgba("#2E4E80"))
    draw_line(c, 5, 9, 9, 7, hex_rgba("#B5F2FF"), 2)
    draw_line(c, 4, 12, 8, 10, hex_rgba("#8AE6FF"), 2)
    finish(c, "windstride_boots.png")

    # 9. Guardian Plate
    c = np.zeros((24, 24, 4), dtype=np.uint8)
    fill_rect(c, 6, 5, 17, 14, hex_rgba("#6E7B8E"))
    fill_rect(c, 8, 13, 15, 19, hex_rgba("#525E70"))
    fill_rect(c, 11, 7, 12, 17, hex_rgba("#D6A73E"))
    fill_rect(c, 8, 9, 15, 10, hex_rgba("#D6A73E"))
    finish(c, "guardian_plate.png")

    # 10. Soul Lantern
    c = np.zeros((24, 24, 4), dtype=np.uint8)
    fill_rect(c, 9, 4, 14, 6, hex_rgba("#4E5663"))
    fill_rect(c, 8, 7, 15, 17, hex_rgba("#2F485E"))
    fill_rect(c, 10, 9, 13, 15, hex_rgba("#4CD9FF"))
    fill_rect(c, 11, 11, 12, 13, hex_rgba("#D6FAFF"))
    fill_rect(c, 8, 17, 15, 19, hex_rgba("#4E5663"))
    finish(c, "soul_lantern.png")


def build_sprite_sheets() -> None:
    knight_sheet = np.zeros((64 * 3, 64 * 4, 4), dtype=np.uint8)
    wizard_sheet = np.zeros((64 * 3, 64 * 4, 4), dtype=np.uint8)
    assassin_sheet = np.zeros((64 * 3, 64 * 4, 4), dtype=np.uint8)
    hunter_sheet = np.zeros((64 * 3, 64 * 4, 4), dtype=np.uint8)
    raider_sheet = np.zeros((48 * 3, 48 * 4, 4), dtype=np.uint8)
    archer_sheet = np.zeros((48 * 3, 48 * 4, 4), dtype=np.uint8)
    imp_sheet = np.zeros((48 * 3, 48 * 4, 4), dtype=np.uint8)
    brute_sheet = np.zeros((48 * 3, 48 * 4, 4), dtype=np.uint8)
    mage_sheet = np.zeros((48 * 3, 48 * 4, 4), dtype=np.uint8)
    warden_sheet = np.zeros((64 * 3, 64 * 4, 4), dtype=np.uint8)

    for r in range(3):
        for c in range(4):
            knight_sheet[r * 64:(r + 1) * 64, c * 64:(c + 1) * 64] = draw_knight_frame(r, c)
            wizard_sheet[r * 64:(r + 1) * 64, c * 64:(c + 1) * 64] = draw_wizard_frame(r, c)
            assassin_sheet[r * 64:(r + 1) * 64, c * 64:(c + 1) * 64] = draw_assassin_frame(r, c)
            hunter_sheet[r * 64:(r + 1) * 64, c * 64:(c + 1) * 64] = draw_hunter_frame(r, c)
            raider_sheet[r * 48:(r + 1) * 48, c * 48:(c + 1) * 48] = draw_raider_frame(r, c)
            archer_sheet[r * 48:(r + 1) * 48, c * 48:(c + 1) * 48] = draw_archer_guard_frame(r, c)
            imp_sheet[r * 48:(r + 1) * 48, c * 48:(c + 1) * 48] = draw_imp_frame(r, c)
            brute_sheet[r * 48:(r + 1) * 48, c * 48:(c + 1) * 48] = draw_brute_frame(r, c)
            mage_sheet[r * 48:(r + 1) * 48, c * 48:(c + 1) * 48] = draw_cursed_mage_frame(r, c)
            warden_sheet[r * 64:(r + 1) * 64, c * 64:(c + 1) * 64] = draw_warden_boss_frame(r, c)

    save_rgba(SPRITE_DIR / "hero_sheet.png", knight_sheet)
    save_rgba(SPRITE_DIR / "hero_knight_sheet.png", knight_sheet)
    save_rgba(SPRITE_DIR / "hero_wizard_sheet.png", wizard_sheet)
    save_rgba(SPRITE_DIR / "hero_assassin_sheet.png", assassin_sheet)
    save_rgba(SPRITE_DIR / "hero_hunter_sheet.png", hunter_sheet)
    save_rgba(SPRITE_DIR / "raider_sheet.png", raider_sheet)
    save_rgba(SPRITE_DIR / "archer_guard_sheet.png", archer_sheet)
    save_rgba(SPRITE_DIR / "imp_sheet.png", imp_sheet)
    save_rgba(SPRITE_DIR / "brute_sheet.png", brute_sheet)
    save_rgba(SPRITE_DIR / "cursed_mage_sheet.png", mage_sheet)
    save_rgba(SPRITE_DIR / "warden_boss_sheet.png", warden_sheet)

    villager_sheet = np.zeros((48, 48 * 4, 4), dtype=np.uint8)
    for c in range(4):
        villager_sheet[:, c * 48:(c + 1) * 48] = draw_villager_frame(c)
    save_rgba(SPRITE_DIR / "villager_sheet.png", villager_sheet)

    npc_worker_sheet = np.zeros((64 * 5, 64 * 4, 4), dtype=np.uint8)
    npc_swordsman_sheet = np.zeros((64 * 3, 64 * 4, 4), dtype=np.uint8)
    npc_archer_sheet = np.zeros((64 * 3, 64 * 4, 4), dtype=np.uint8)
    for c in range(4):
        for r in range(5):
            npc_worker_sheet[r * 64:(r + 1) * 64, c * 64:(c + 1) * 64] = draw_worker_64_frame(r, c)
        for r in range(3):
            npc_swordsman_sheet[r * 64:(r + 1) * 64, c * 64:(c + 1) * 64] = draw_swordsman_64_frame(r, c)
            npc_archer_sheet[r * 64:(r + 1) * 64, c * 64:(c + 1) * 64] = draw_archer_64_frame(r, c)
    save_rgba(SPRITE_DIR / "npc_worker_sheet.png", npc_worker_sheet)
    save_rgba(SPRITE_DIR / "npc_swordsman_sheet.png", npc_swordsman_sheet)
    save_rgba(SPRITE_DIR / "npc_archer_sheet.png", npc_archer_sheet)
    build_relic_icons()
    build_skill_and_class_icons()


def draw_pointed_leaf(
    c: np.ndarray,
    sx: float,
    sy: float,
    ex: float,
    ey: float,
    max_w: float,
    col_base: tuple[int, int, int, int],
    col_body: tuple[int, int, int, int],
    col_tip: tuple[int, int, int, int],
) -> None:
    """Draw a crisp binary-alpha pointed diamond/spade pixel leaf with clear separation."""
    h, w, _ = c.shape
    vx = ex - sx
    vy = ey - sy
    length_sq = vx * vx + vy * vy
    if length_sq < 1e-4:
        return
    length = float(np.sqrt(length_sq))
    ux, uy = vx / length, vy / length
    px_dir, py_dir = -uy, ux

    for y in range(h):
        for x in range(w):
            dx = x - sx
            dy = y - sy
            along = (dx * ux + dy * uy) / length
            if along < 0.0 or along > 1.02:
                continue
            perp = abs(dx * px_dir + dy * py_dir)
            t = float(np.clip(along, 0.0, 1.0))
            # Slim stem base (0..0.3), fat spade belly (~0.52), clean pointed tip
            if t < 0.52:
                profile = 0.14 + 0.86 * (t / 0.52) ** 1.15
            else:
                profile = max(0.0, (1.0 - t) / 0.48) ** 0.90
            half_w = max_w * 0.5 * profile
            if perp <= half_w:
                if t < 0.30:
                    c[y, x] = col_base
                elif t > 0.80:
                    c[y, x] = col_tip
                else:
                    c[y, x] = col_body


def make_botanical_foliage(rng: np.random.Generator) -> None:
    # Runehold juicy meadow greens (2-3 clean flat pixel tones, zero mint washout)
    ol_d = hex_rgba("#4A9C28")
    ol_m = hex_rgba("#68C238")
    ol_h = hex_rgba("#7AD246")

    # 1. Signature Runehold 5-Leaf Spade/Diamond Rosette (22x16 RGBA)
    broad = np.zeros((16, 22, 4), dtype=np.uint8)
    rosette_leaves = [
        # Outer low wings first (slightly deeper green behind center leaves)
        (9.0, 14.8, 1.2, 8.8, 3.8, ol_d, ol_d, ol_m),
        (12.0, 14.8, 19.8, 9.0, 3.8, ol_d, ol_d, ol_m),
        # Mid angled spade leaves clearly separated by V-notches
        (9.6, 14.8, 3.8, 3.4, 4.6, ol_d, ol_m, ol_h),
        (11.4, 14.8, 17.4, 4.0, 4.6, ol_d, ol_m, ol_h),
        # Tall center spade leaf in front
        (10.5, 14.8, 10.5, 1.2, 5.2, ol_d, ol_m, ol_h),
    ]
    for sx, sy, ex, ey, mw, cd, cm, ch in rosette_leaves:
        draw_pointed_leaf(broad, sx, sy, ex, ey, mw, cd, cm, ch)
    broad[15, 9:13] = ol_d
    save_rgba(TEX_DIR / "tex_broadleaf_olive.png", broad)

    # 2. Darker Chunky Companion Grass Tuft (18x14 RGBA) with clear blade separation
    gr_d = hex_rgba("#3D8620")
    gr_m = hex_rgba("#54A82C")
    gr_h = hex_rgba("#66BC36")
    grass = np.zeros((14, 18, 4), dtype=np.uint8)
    grass_blades = [
        (7.5, 13.5, 1.4, 6.2, 2.0),
        (8.2, 13.5, 4.6, 2.6, 2.2),
        (9.0, 13.5, 8.8, 1.2, 2.4),
        (9.8, 13.5, 13.2, 2.8, 2.2),
        (10.6, 13.5, 16.4, 6.4, 2.0),
    ]
    for sx, sy, ex, ey, mw in grass_blades:
        draw_pointed_leaf(grass, sx, sy, ex, ey, mw, gr_d, gr_m, gr_h)
    grass[13, 7:12] = gr_d
    save_rgba(TEX_DIR / "tex_grass_soft.png", grass)

    # 3. Chunky Stepped Pixel Fern Fronds (20x16 RGBA)
    fn_d = hex_rgba("#428C24")
    fn_m = hex_rgba("#5AB031")
    fn_h = hex_rgba("#6EC43E")
    fern = np.zeros((16, 20, 4), dtype=np.uint8)
    fronds = [
        (9.0, 15.0, 2.6, 5.0, 10),
        (10.0, 15.0, 10.0, 1.4, 12),
        (11.0, 15.0, 17.0, 5.6, 10),
    ]
    for sx, sy, ex, ey, steps in fronds:
        for i in range(steps + 1):
            t = i / float(steps)
            px = int(round(sx + (ex - sx) * t))
            py = int(round(sy + (ey - sy) * t + 1.4 * t * t))
            col = fn_d if t < 0.25 else (fn_m if t < 0.78 else fn_h)
            fill_rect(fern, px, py, px, py, col)
            if 2 <= i <= steps - 1 and i % 2 == 0:
                span = 2 if t < 0.7 else 1
                fill_rect(fern, px - span, py, px + span, py, col)
    fern[15, 9:12] = fn_d
    save_rgba(TEX_DIR / "tex_fern_delicate.png", fern)

    # 4. Sparse Jewel Wildflowers (14x14 RGBA — crisp stems + bold blooms, no messy grass rug)
    stem_d = hex_rgba("#3D8422")
    stem_m = hex_rgba("#55A82E")

    # Bluebell: crisp filled 4-petal X-star blossom (no hollow square box)
    blue_fl = np.zeros((14, 14, 4), dtype=np.uint8)
    draw_line(blue_fl, 7, 13, 7, 7, stem_d, 1)
    fill_rect(blue_fl, 5, 11, 6, 12, stem_m)
    fill_rect(blue_fl, 8, 10, 9, 11, stem_m)
    b_outer = hex_rgba("#2B5CEB")
    b_mid = hex_rgba("#4A84FF")
    b_core = hex_rgba("#82B4FF")
    for dx, dy in [(-2, -2), (2, -2), (-2, 2), (2, 2)]:
        fill_rect(blue_fl, 7 + dx, 5 + dy, 7 + dx, 5 + dy, b_outer)
    for dx, dy in [(-1, -1), (1, -1), (-1, 1), (1, 1)]:
        fill_rect(blue_fl, 7 + dx - 1, 5 + dy, 7 + dx + 1, 5 + dy, b_mid)
        fill_rect(blue_fl, 7 + dx, 5 + dy - 1, 7 + dx, 5 + dy + 1, b_mid)
    blue_fl[5, 7] = b_core
    blue_fl[4, 7] = b_mid
    blue_fl[6, 7] = b_mid
    blue_fl[5, 6] = b_mid
    blue_fl[5, 8] = b_mid
    save_rgba(TEX_DIR / "tex_flowers_blue.png", blue_fl)

    # Pink wildflowers: tiny stem sprig + 3 small irregular dainty pink florets
    pink_fl = np.zeros((14, 14, 4), dtype=np.uint8)
    draw_line(pink_fl, 7, 13, 7, 7, stem_d, 1)
    draw_line(pink_fl, 7, 11, 3, 8, stem_m, 1)
    draw_line(pink_fl, 7, 10, 10, 7, stem_m, 1)
    p_petal = hex_rgba("#D9689E")
    p_core = hex_rgba("#F49DC8")
    # Small diamond cross florets
    for fx, fy in [(6, 4), (3, 7), (10, 6)]:
        pink_fl[fy, fx] = p_core
        pink_fl[fy - 1, fx] = p_petal
        pink_fl[fy + 1, fx] = p_petal
        pink_fl[fy, fx - 1] = p_petal
        pink_fl[fy, fx + 1] = p_petal
    save_rgba(TEX_DIR / "tex_flowers_pink.png", pink_fl)

    # Orange marigolds: tiny stem sprig + 3 warm marigold florets
    orange_fl = np.zeros((14, 14, 4), dtype=np.uint8)
    draw_line(orange_fl, 7, 13, 7, 7, stem_d, 1)
    draw_line(orange_fl, 7, 11, 3, 8, stem_m, 1)
    draw_line(orange_fl, 7, 10, 10, 7, stem_m, 1)
    o_outer = hex_rgba("#E88212")
    o_mid = hex_rgba("#FFA826")
    o_core = hex_rgba("#FFE060")
    for fx, fy in [(6, 4), (3, 7), (10, 6)]:
        fill_rect(orange_fl, fx - 1, fy - 1, fx + 1, fy + 1, o_outer)
        orange_fl[fy - 1, fx] = o_mid
        orange_fl[fy, fx - 1] = o_mid
        orange_fl[fy, fx + 1] = o_mid
        orange_fl[fy + 1, fx] = o_mid
        orange_fl[fy, fx] = o_core
    save_rgba(TEX_DIR / "tex_flowers_orange.png", orange_fl)

    # 5. Fluffy Dense Golden Wheat Bunch (24x32 RGBA)
    wheat = np.zeros((32, 24, 4), dtype=np.uint8)
    stem_d = hex_rgba("#8A5B1F")
    stem_m = hex_rgba("#B37B29")
    head_d = hex_rgba("#C87E1E")
    head_m = hex_rgba("#E99E28")
    head_h = hex_rgba("#FFCA48")
    head_t = hex_rgba("#FFE688")
    stalks = [(4, 5, -2), (8, 2, -1), (12, 1, 0), (16, 2, 1), (20, 5, 2)]
    for sx, h_off, lean in stalks:
        for y in range(15 + h_off, 32):
            t = 1.0 - (y - 15) / 17.0
            px = sx + int(round(lean * t * 0.5))
            wheat[y, px] = stem_d if y > 26 else stem_m
        hx = sx + lean
        top_y = 2 + h_off
        bot_y = 16 + h_off
        for y in range(top_y, bot_y):
            w_rad = 2 if top_y + 2 <= y <= bot_y - 3 else 1
            for dx in range(-w_rad, w_rad + 1):
                px = hx + dx
                if 0 <= px < 24:
                    if y < top_y + 3:
                        wheat[y, px] = head_t
                    elif abs(dx) == w_rad:
                        wheat[y, px] = head_d if (y + dx) % 2 == 0 else head_m
                    else:
                        wheat[y, px] = head_h if (y + int(rng.integers(0, 2))) % 2 == 0 else head_m
    save_rgba(TEX_DIR / "tex_wheat_stalk.png", wheat)

    # 6. Vibrant Emerald Pine Needle Bough Cutout (32x32 RGBA)
    bough = np.zeros((32, 32, 4), dtype=np.uint8)
    p0 = hex_rgba("#1B662E")
    p1 = hex_rgba("#2A873B")
    p2 = hex_rgba("#3FA94B")
    p3 = hex_rgba("#5CC45D")
    for y in range(2, 30):
        t = (y - 2) / 27.0
        half_w = int(round(2.0 + t * 13.0))
        if y % 5 == 0:
            half_w = max(2, half_w - 3)
        for x in range(16 - half_w, 16 + half_w + 1):
            dist_edge = abs(x - 16) / max(1.0, float(half_w))
            if y > 26 and (x % 3 == 0):
                continue
            if dist_edge > 0.72 and y < 22:
                bough[y, x] = p3 if rng.random() > 0.3 else p2
            elif t < 0.35:
                bough[y, x] = p2 if rng.random() > 0.35 else p1
            elif y > 22:
                bough[y, x] = p0 if rng.random() > 0.35 else p1
            else:
                bough[y, x] = p1 if rng.random() > 0.35 else p2
    save_rgba(TEX_DIR / "tex_pine_bough.png", bough)


def make_surface_textures(rng: np.random.Generator) -> None:
    # Cool medieval grey-blue stone blocks (matching Video #3)
    w, h = 32, 32
    mortar = np.array(hex_rgb("#3D4654"))
    stones = np.array([
        hex_rgb("#637082"),
        hex_rgb("#7D8B9E"),
        hex_rgb("#98A7BA"),
        hex_rgb("#546070"),
    ])
    arr = np.tile(mortar, (h, w, 1))
    for row in range(4):
        y0 = row * 8
        off = 4 if row % 2 else 0
        for col in range(4):
            x0 = (col * 8 + off) % w
            b = stones[rng.integers(0, len(stones))]
            for dy in range(1, 7):
                for dx in range(1, 7):
                    arr[(y0 + dy) % h, (x0 + dx) % w] = np.clip(b + rng.integers(-4, 5, size=3), 0, 255)
    for y in range(6):
        for x in range(w):
            if rng.random() < (0.45 - y * 0.06):
                arr[y, x] = hex_rgb("#4B8E2C") if rng.random() > 0.35 else hex_rgb("#66AE3B")
    save_rgb(TEX_DIR / "tex_stone_ruin.png", arr)

    # Rich warm dark timber planks (32x32)
    arr = np.zeros((32, 32, 3), dtype=np.int32)
    wood = np.array([hex_rgb("#3B2315"), hex_rgb("#4F301D"), hex_rgb("#633D26"), hex_rgb("#764A2F")])
    for x in range(32):
        seam = (x % 8 == 0)
        for y in range(32):
            arr[y, x] = wood[0] if seam else wood[rng.choice([1, 2, 2, 3])]
    for band_y in [6, 7, 24, 25]:
        for x in range(32):
            arr[band_y, x] = hex_rgb("#484E57") if band_y in (6, 24) else hex_rgb("#2F343B")
    save_rgb(TEX_DIR / "tex_wood_palisade.png", arr)

    # Pine needles fallback + warm cinnamon bark (matching Video #3)
    needles = np.array([hex_rgb("#1B662E"), hex_rgb("#2A873B"), hex_rgb("#3FA94B"), hex_rgb("#5CC45D")])
    arr = np.zeros((32, 32, 3), dtype=np.int32)
    for y in range(32):
        for x in range(32):
            idx = 1 + ((y // 4) % 2)
            if (x * 2 + y) % 5 == 0 and rng.random() > 0.35:
                idx = 3
            elif rng.random() < 0.22:
                idx = 0
            arr[y, x] = needles[idx]
    save_rgb(TEX_DIR / "tex_pine_needles.png", arr)

    bark = np.array([hex_rgb("#6E3418"), hex_rgb("#8B4622"), hex_rgb("#A4562B")])
    arr = np.zeros((32, 16, 3), dtype=np.int32)
    for x in range(16):
        for y in range(32):
            arr[y, x] = bark[0] if x % 4 == 0 else bark[rng.choice([1, 1, 2])]
    save_rgb(TEX_DIR / "tex_pine_bark.png", arr)

    arr = np.zeros((32, 32, 3), dtype=np.int32)
    char = np.array([hex_rgb("#1B120F"), hex_rgb("#2C1C15"), hex_rgb("#42281C")])
    for y in range(32):
        for x in range(32):
            arr[y, x] = char[rng.integers(0, len(char))]
    for _ in range(28):
        arr[int(rng.integers(0, 32)), int(rng.integers(0, 32))] = hex_rgb("#FF6E1A")
    save_rgb(TEX_DIR / "tex_bonfire_logs.png", arr)

    soil = np.array([hex_rgb("#2A1D16"), hex_rgb("#3A2920"), hex_rgb("#4C372B")])
    arr = np.zeros((32, 32, 3), dtype=np.int32)
    for y in range(32):
        ridge = (y % 8 < 5)
        for x in range(32):
            arr[y, x] = soil[rng.choice([1, 2])] if ridge else soil[0]
    save_rgb(TEX_DIR / "tex_tilled_soil.png", arr)

    water = np.array([hex_rgb("#173F52"), hex_rgb("#1E5066"), hex_rgb("#27647E")])
    arr = water[rng.choice([0, 1, 1, 2], size=(32, 32))]
    for _ in range(18):
        x, y = int(rng.integers(0, 29)), int(rng.integers(0, 32))
        arr[y, x:x + 3] = hex_rgb("#54A9C7")
    save_rgb(TEX_DIR / "tex_pixel_water.png", arr)


def main() -> None:
    rng = np.random.default_rng(2026)
    build_sprite_sheets()
    make_botanical_foliage(rng)
    make_surface_textures(rng)
    print("Sprites:", sorted(p.name for p in SPRITE_DIR.glob("*.png")))
    print("Textures:", sorted(p.name for p in TEX_DIR.glob("*.png")))


if __name__ == "__main__":
    main()

# OLED Black theme for Blender: pure-black surfaces, white accents, no purple, no menu shadows.
# Run: /Applications/Blender.app/Contents/MacOS/Blender -b -noaudio -P ~/ai-themes/blender_oled_theme.py
import bpy, colorsys

t = bpy.context.preferences.themes[0]
ui = t.user_interface

def alpha_of(v):
    return v[3] if len(v) == 4 else None

def setc(obj, name, rgb, keep_alpha=True, force_opaque=False):
    cur = getattr(obj, name)
    if len(cur) == 4:
        a = 1.0 if force_opaque else cur[3]
        setattr(obj, name, (rgb[0], rgb[1], rgb[2], a))
    else:
        setattr(obj, name, rgb)

BLACK = (0.0, 0.0, 0.0)
PANEL = (0.0, 0.0, 0.0)
RAISED = (0.075, 0.075, 0.075)     # buttons
RAISED_DARK = (0.04, 0.04, 0.04)
FIELD = (0.03, 0.03, 0.03)
OUTLINE = (0.16, 0.16, 0.16)
WHITE = (1.0, 1.0, 1.0)
SEL_BG = (0.92, 0.92, 0.92)        # white accent selection
SEL_TEXT = (0.0, 0.0, 0.0)

BG_KEYS = {"back"}
HEADER_KEYS = {"header"}

def is_purple(c):
    if len(c) < 3: return False
    h, s, v = colorsys.rgb_to_hsv(c[0], c[1], c[2])
    return s > 0.15 and 0.66 <= h <= 0.86

changed = {"bg": 0, "purple": 0}

def walk(obj, path):
    for p in obj.bl_rna.properties:
        n = p.identifier
        if n == "rna_type": continue
        try: v = getattr(obj, n)
        except Exception: continue
        if p.type == 'POINTER' and v is not None and hasattr(v, 'bl_rna'):
            walk(v, path + "." + n)
        elif p.type == 'FLOAT' and getattr(p, 'subtype', '') in ('COLOR', 'COLOR_GAMMA'):
            full = path + "." + n
            # editor surfaces -> pure black, opaque
            if (n in BG_KEYS or n in HEADER_KEYS) and (".space" in full or full.startswith("theme.regions")):
                setc(obj, n, BLACK, force_opaque=True); changed["bg"] += 1; continue
            if full.endswith("gradients.gradient") or full.endswith("gradients.high_gradient"):
                setc(obj, n, BLACK); changed["bg"] += 1; continue
            if full.endswith("panelcolors.back") or full.endswith("panelcolors.sub_back") or full.endswith("panelcolors.header"):
                setc(obj, n, PANEL); changed["bg"] += 1; continue
            if is_purple(v):
                g = 0.2126 * v[0] + 0.7152 * v[1] + 0.0722 * v[2]
                g = max(g, 0.55) if ".syntax_" in full or "info_debug" in full else g
                setc(obj, n, (g, g, g)); changed["purple"] += 1

walk(t, "theme")

# gradient background -> flat single color
try:
    t.view_3d.space.gradients.background_type = 'SINGLE_COLOR'
except Exception as e:
    print("gradient type:", e)

# widgets
def wset(w, **kw):
    for k, rgb in kw.items():
        if hasattr(w, k):
            setc(w, k, rgb)

for name in [a for a in dir(ui) if a.startswith("wcol_")]:
    w = getattr(ui, name)
    if not hasattr(w, "inner"):
        continue
    wset(w, inner=RAISED, outline=OUTLINE, outline_sel=WHITE)
    if name in ("wcol_text",):
        wset(w, inner=FIELD, inner_sel=RAISED_DARK)
    if name in ("wcol_menu_back", "wcol_tooltip"):
        wset(w, inner=BLACK)
    if name in ("wcol_menu_item",):
        wset(w, inner_sel=SEL_BG, text_sel=SEL_TEXT)
    elif name in ("wcol_num", "wcol_numslider"):
        wset(w, inner=FIELD, item=WHITE, inner_sel=RAISED_DARK)
    elif name in ("wcol_list_item",):
        wset(w, inner_sel=(0.18, 0.18, 0.18), outline_sel=WHITE)
    elif name in ("wcol_box",):
        wset(w, inner=BLACK)
    elif name in ("wcol_tab",):
        wset(w, inner=BLACK, inner_sel=(0.1, 0.1, 0.1), item=BLACK, outline=BLACK, outline_sel=BLACK)
    elif name in ("wcol_progress",):
        wset(w, inner=FIELD, inner_sel=WHITE, item=WHITE)
    elif name in ("wcol_pulldown", "wcol_scroll"):
        pass
    else:
        if hasattr(w, "inner_sel"):
            wset(w, inner_sel=SEL_BG, text_sel=SEL_TEXT)

ui.menu_shadow_width = 0
ui.menu_shadow_fac = 0.0
ui.icon_saturation = 0.0

bpy.ops.wm.save_userpref()
print("OLED theme applied:", changed)

# tools/refs - reference grid pipeline

Reference images only. Nothing under art/refs/ may ship in the game: it is not
mapped into the Rojo project, and it must never be uploaded as an asset.

1. Generate ONE grid sheet (3x3 or 4x4) with a prompt from PROMPT_TEMPLATES.md.
2. Save it as art/refs/<category>/sheet_XX.png.
3. Slice it:
   python3 tools/refs/slice_sheet.py <sheet.png> --rows 4 --cols 4 --out <dir> --prefix <category>_sheet_XX
   Output: panel_<prefix>_<row><col>.png plus panels.json (boxes, detection mode).
   --mode fixed uses an even grid; default auto cuts through the middle of each gutter.
4. Record prompt, panel -> subject and cost in art/refs/index.json.

Needs Python 3 with Pillow only.

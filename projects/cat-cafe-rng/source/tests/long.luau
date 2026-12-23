-- Uzun koşu: normal testler + uzun simülasyonlar (t.long). Lune: lune run tests/long
-- Studio test aracı bu modülü require eder (sync_to_studio.py --long). @lune/process kullanılmaz.
_G.KEDI_LONG = true
require("./run")

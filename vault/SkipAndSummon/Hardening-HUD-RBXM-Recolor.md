# Skip and Summon HUD

The owner approved a direct visual import of `CashGrabGUI.rbxm` from Boost/boost-resources, channel `1582447030012485782`.

I scanned all six scripts without running them. I found no external asset requires, dynamic code loads, HTTP calls, environment access, teleports or kicks. The server script wrote player data and handled receipts. I removed all six scripts, both remotes and all three bindable events.

The HUD keeps the original icons, studs, highlights and layout. Gold #FFCE45 marks Shop and SKIP. Teal #2FD6C3 marks Aquarium and Auto. Purple #B44CFF and indigo #5B2A86 replace the red and rainbow accents. Moonlight #D5F6FF brightens Lakes. Void #141024 replaces black outlines.

The game’s controllers handle input and live values. The previews use sample data. Studio still needs a check for asset loading and phone controls.

![[img/hud_rbxm_recolor_sheet.jpg]]

- Sheet: ![[img/hud_rbxm_recolor_sheet.jpg]] (box copy: /workspace/roblox-feel/map-v7/hud_rbxm_recolor_sheet.jpg)
- Intake scan: [[HUD-RBXM-Intake-Scan]]
- Local commit: 7847ce6

## Typography fix

The imported HUD already used `rbxasset://fonts/families/Montserrat.json` with `Enum.FontWeight.Heavy` (900) and `Enum.FontStyle.Normal`. The client was adding a second outline and thinning the original on phones.

The client now leaves the model’s lettering intact. Round black outlines scale with the text. Buttons and counters have more space and a 2 px shadow. SKIP uses a 3 px shadow. Tank opens the aquarium, Jobs opens Dock Jobs, and the counters show the balance and income per second.

![[img/hud_fonts_fix_sheet.jpg]]

- Sheet: ![[img/hud_fonts_fix_sheet.jpg]] (box copy: /workspace/roblox-feel/map-v7/hud_fonts_fix_sheet.jpg)
- Local commit: 8c3e700

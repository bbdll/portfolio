# CashGrabGUI intake

Source `refs/in/CashGrabGUI.rbxm` from Boost/boost-resources, channel 1582447030012485782. Owner approved the direct visual import.

SHA-256 `016736fd097ff51ea1364eb00ccd9494b322fa32c74dff04eae379f2495aaa1e`

Lune 0.11.2 deserialized the model as data. I scanned all six Lua sources without executing them. No numeric asset require, loadstring, HttpService, getfenv, setfenv, InsertService, GetObjects, teleport call or player kick appeared. Three requires load the local HUDConfig module. Teleporter is a pass name. The wheel uses a local variable named kick for a pointer tween.

| Class | Full path | Source bytes | Findings |
| --- | --- | ---: | --- |
| ModuleScript | `CashGrabInterface.ReplicatedStorage.HUDConfig` | 3501 | Pass, reward and product configuration. No suspicious calls. |
| Script | `CashGrabInterface.ServerScriptService.HUDServer` | 9826 | Local require L8. Opens PlayerData_v1 L20, writes and reads L74/80. Owns OnServerInvoke L228 and ProcessReceipt L245. Handles pass purchases L272. Conflicts with game persistence and receipts. |
| LocalScript | `CashGrabInterface.StarterGui.MainHUD.PanelController` | 16330 | Local require L13. Invokes spins, gifts, claims, redemption and group checks. Prompts purchases L214/216/259 and group join L298. |
| LocalScript | `CashGrabInterface.StarterGui.MainHUD.HUDController` | 9590 | Local sound, input, bindable dispatch, RenderStepped and counter tweens. No suspicious calls. |
| LocalScript | `CashGrabInterface.StarterGui.MainHUD.ShopMenu.ShopMenuController` | 12515 | Local require L15. Fires local button events, changes blur and animates product displays. |
| LocalScript | `CashGrabInterface.StarterGui.MainHUD.Settings.SettingsController` | 8063 | Changes sound groups, effects and lighting locally. No suspicious calls. |

Only the MainHUD ScreenGui and allowlisted visual descendants enter the template. Excluded all six scripts, both remotes (HUDNotify, HUDRequest), three BindableEvents (ButtonClicked and two Open events), and four packaging folders including the root. Removed third-party tags, attributes, purchase text and unused panel copy. No foreign source or remote handlers retained.

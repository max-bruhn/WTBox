# WTBox

**Opt-in translation compose box for vanilla WoW (1.12) clients, built on top of [WoWTranslate](https://github.com/paokkerkir/wow-translate). Works both ways: English → Chinese for English speakers, Chinese → English for Chinese speakers (中文界面已支持).**

WoWTranslate's automatic outgoing translation is all-or-nothing per channel: with it enabled, *everything* you type gets translated — annoying when you play with speakers of your own language too. WTBox solves this: your normal chat is **never touched**. When you want to say something in the other language, you use a small compose box: type in your language, hit Translate, review (or edit) the result, and send it to the right channel.

The translation direction follows your WoWTranslate config (`outgoingFromLang` → `outgoingToLang`), so a Chinese player with zh→en outgoing automatically gets a ZH→EN box — and the UI itself switches to Chinese (auto-detected, or force with `/wtb lang en|zh|auto`).

```
+--------------------------------------+
| WTBox                 [status]  ⚙  x |
| [S][Y][P][R][BG][G][W] [whisper to ] |
| [ english input                    ] |
| [ chinese preview (editable)       ] |
|  back: english back-translation      |
| [Translate][Send CN][Send EN][Verify]|
+--------------------------------------+
```

## Features

- **Opt-in only** — outgoing chat is never intercepted; the box is a separate tool
- **Quick channel buttons** — Say / Yell / Party / Raid / Battleground / Guild / Whisper, one click, active channel lit in its chat color
- **Smart channel preselect** — opens on BG when you're in a battleground, Raid when in raid, Party when grouped, Say otherwise; whisper pre-fills the last person who whispered you. Backs off as soon as you pick a channel manually
- **Editable preview** — the Chinese translation lands in an edit box; fix it before sending
- **Verify** — back-translates the Chinese preview to English in-game, so you can sanity-check meaning without leaving the game (the 1.12 client can't copy Chinese text to the clipboard)
- **Glossary aware** — runs text through WoWTranslate's exact + partial WoW-term glossaries before machine translation; ships its own `WTBox_Glossary.lua` for custom additions that survive WoWTranslate updates
- **pfUI styling** — skins itself with pfUI's API when pfUI is loaded; falls back to a flat dark style otherwise
- **Settings UI** — gear button opens a panel: pin-open checkbox, chat-log checkbox, background opacity slider (text always stays 100% opaque)
- **Remembers state** — open/closed state, position, channel, and settings persist across relogs; if the saved position ends up off-screen after a UI-scale change, the box re-centers itself
- **Keyboard-friendly** — the box only captures the keyboard when you click directly into a text field; clicking the world or the box background gives your movement keys back
- **Zero idle cost** — no `OnUpdate`, no timers; a pinned/open box is just a few static textures

## Requirements

- WoW **1.12** client (Turtle WoW–based clients work)
- [WoWTranslate](https://github.com/paokkerkir/wow-translate) — both its **DLL** (loaded via your DLL injector's `dlls.txt`) and its **addon** must be installed and working. WTBox declares it as a hard dependency and uses its translation engine.

## Installation

1. Install and verify WoWTranslate first (`/wt` in-game should open its config).
2. Copy the `WTBox` folder into `Interface\AddOns\`.
3. Restart the client. You should see `WTBox loaded.` in chat.

## Usage

| Command | Effect |
|---|---|
| `/wtb` | Toggle the box (open state persists across relogs) |
| `/wtb <text>` | Open the box and translate `<text>` immediately |
| `/wtb pin` | Keep the box open permanently |
| `/wtb alpha <0-100>` | Background opacity |
| `/wtb lang en\|zh\|auto` | UI language (auto follows your translation direction) |
| `/wtb reset` | Reset position to the default corner |
| `/wtb log on\|off` | Chat logging to `Logs\WoWChatLog.txt` (for glossary mining) |
| `/wtb help` | List commands |

Workflow: click into the input → type English → **Enter** (or Translate) → review the Chinese → **Enter** in the preview (or Send CN). `Send EN` sends your original English instead. Everything also works mouse-only.

## Custom glossary

`WTBox_Glossary.lua` holds your own term mappings, merged into WoWTranslate's tables at load:

```lua
WTBox_OutGlossary["lumber mill"] = "伐木场"   -- English -> Chinese (outgoing)
WTBox_InGlossary["伐木场"] = "lumber mill"    -- Chinese -> English (incoming)
```

Keep outgoing entries to unambiguous WoW terms — everyday words would get force-replaced mid-sentence. A practical way to grow the glossary: enable chat logging (`/wtb log on` or the settings checkbox — off by default; it uses the game's own `LoggingChat` API to write visible chat to `Logs\WoWChatLog.txt`), then periodically mine that file for recurring slang that machine translation garbled.

## How it works

WTBox contains no networking and no translation logic of its own. It calls WoWTranslate's public Lua API (`WoWTranslate_API.TranslateOutgoing` / `.Translate`), which hands requests to the WoWTranslate DLL; the DLL does HTTP on a worker thread and the addon polls for results only while a request is in flight. Sending uses the stock `SendChatMessage` — by the time text is sent, it's just text.

## License

MIT — see [LICENSE](LICENSE).

## Credits

- [WoWTranslate](https://github.com/paokkerkir/wow-translate) by belthazor — the translation engine this addon builds on
- [pfUI](https://github.com/shagu/pfUI) by Shagu — optional skinning

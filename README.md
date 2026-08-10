# WTBox

**Opt-in translation compose box for vanilla WoW (1.12) clients, built on top of [WoWTranslate](https://github.com/paokkerkir/wow-translate). Works both ways: English → Chinese for English speakers, Chinese → English for Chinese speakers (中文界面已支持).**

WoWTranslate's automatic outgoing translation is all-or-nothing per channel: with it enabled, *everything* you type gets translated — annoying when you also play with speakers of your own language. WTBox solves this: your normal chat is **never touched**. When you want to say something in the other language, you use a small compose box: type in your language, hit Translate, review (or edit) the result, and send it to the right channel.

The translation direction follows your WoWTranslate config (`outgoingFromLang` → `outgoingToLang`), so a Chinese player with zh→en outgoing automatically gets a ZH→EN box — and the UI itself switches to Chinese (auto-detected, or force with `/wtb lang en|zh|auto`).

```
+--------------------------------------+
| WTBox  EN>ZH        [status]  ...  x |
| [S][Y][P][R][BG][G][O][W][Ch] [tgt ] |
| [ your text                      x ] |
| [ translation preview (editable)   ] |
|  back: back-translation check        |
| [Translate][Send ZH][Send EN][Verify]|
+--------------------------------------+
```

## Features

- **Opt-in only** — outgoing chat is never intercepted; the box is a separate tool
- **One-click send** — `Send ZH` with untranslated text translates and posts as soon as the result arrives; glossary phrases post instantly with no network round-trip
- **Quick channel buttons** — Say / Yell / Party / Raid / BG / Guild / Officer / Whisper / Channel; fixed positions, channels you can't use right now are dimmed
- **Smart channel preselect** — opens on BG in a battleground, Raid in a raid, Party in a group, Say otherwise; backs off as soon as you pick manually
- **Drop-up pickers** — the Ch button lists your joined channels by name (World, Trade, …); the W button lists your last 5 whisper contacts
- **Editable preview + Verify** — fix the translation before sending, or back-translate it in-game to check the meaning (the 1.12 client can't copy Chinese text to the clipboard)
- **Glossary aware** — WoW terms (dungeon names, battleground callouts, slang) are handled through curated glossaries before machine translation; add your own in `WTBox_Glossary.lua`
- **Keybinding** — bind a key (Key Bindings → WTBox) that opens the box and focuses the input
- **pfUI styling** — skins itself with pfUI when present; flat dark fallback otherwise
- **Stays out of your way** — keyboard is only captured when you click into a text field; clicking the world releases it. Window position, opacity, open state, and settings persist; if a UI-scale change strands it off-screen, it re-centers itself
- **Zero idle cost** — no OnUpdate handlers, no timers; event-driven only

## Requirements

**[WoWTranslate](https://github.com/paokkerkir/wow-translate) is required.** WTBox contains no translation engine of its own — it drives WoWTranslate's, which does the actual translating (free Google endpoint, no API key). Install both its DLL and its addon and confirm `/wt` works in-game before installing WTBox. Without it, the game's addon list will show WTBox as *"Dependency missing: WoWTranslate"* and refuse to load it — that is expected, not a bug.

A vanilla **1.12** client (Turtle WoW–style servers) is assumed.

## Installation (step by step)

1. **Install WoWTranslate first** — download and follow the instructions at
   https://github.com/paokkerkir/wow-translate (its DLL goes next to `WoW.exe` and into your `dlls.txt`; its addon goes into `Interface\AddOns\`).
2. **Download WTBox**: on this page, click the green **Code** button → **Download ZIP**.
   (If a `.zip` is attached under [Releases](../../releases), prefer that one — its folder is already named correctly.)
3. **Unpack the ZIP.** If the folder inside is called `WTBox-master` or `WTBox-main`, **rename it to exactly `WTBox`** — WoW addons only load when the folder name matches.
4. **Move the `WTBox` folder** into your game's addon directory:
   `<your WoW folder>\Interface\AddOns\WTBox`
   Check you got the nesting right: the file `...\Interface\AddOns\WTBox\WTBox.toc` must exist (not `...\WTBox\WTBox\WTBox.toc`).
5. **Restart the game completely.** At the character screen, click **AddOns** and confirm WTBox is listed and enabled.
6. In-game you'll see `WTBox loaded.` in chat. Type **`/wtb`** to open the box.

**Troubleshooting**
- *WTBox isn't in the addon list* → folder name or nesting is wrong (step 3/4).
- *"Dependency missing: WoWTranslate"* → step 1 wasn't completed; WTBox needs it to run.
- *Box translates nothing / errors about the DLL* → WoWTranslate's DLL isn't being loaded; check its install instructions (`dlls.txt`).

## Usage

| Command | Effect |
|---|---|
| `/wtb` | Toggle the box (open state persists across relogs) |
| `/wtb <text>` | Open the box and translate `<text>` immediately |
| `/wtb pin` | Keep the box open permanently |
| `/wtb alpha <0-100>` | Background opacity (text stays fully opaque) |
| `/wtb lang en\|zh\|auto` | UI language (auto follows your translation direction) |
| `/wtb reset` | Reset position to the default corner |
| `/wtb help` | List commands |

Workflow: click into the input → type → **Enter** (translate) → review → **Enter** in the preview (send). Or just type and click **Send ZH** — it translates and posts in one step. **Send EN** posts your original text instead. A `...` button in the title bar opens settings (pin, opacity).

## Custom glossary

`WTBox_Glossary.lua` holds your own term mappings, merged into WoWTranslate's tables at load (so WoWTranslate updates never overwrite them):

```lua
WTBox_OutGlossary["lumber mill"] = "伐木场"   -- English -> Chinese (outgoing)
WTBox_InGlossary["伐木场"] = "lumber mill"    -- Chinese -> English (incoming)
```

Keep outgoing entries to unambiguous WoW terms — everyday words would get force-replaced mid-sentence. Tip for finding gaps: the stock `/chatlog` command makes the client write chat to `Logs\WoWChatLog.txt`; skim it after a session for slang the machine translation garbled, and add those terms. Good entries are welcome as GitHub issues — curated ones ship to everyone.

## How it works

WTBox contains no networking and no translation logic of its own. It calls WoWTranslate's public Lua API (`WoWTranslate_API.TranslateOutgoing` / `.Translate`), which hands requests to the WoWTranslate DLL; the DLL does HTTP on a worker thread and the addon polls for results only while a request is in flight. Sending uses the stock `SendChatMessage` — by the time text is sent, it's just text.

## License

MIT — see [LICENSE](LICENSE).

## Credits

- [WoWTranslate](https://github.com/paokkerkir/wow-translate) by belthazor — the translation engine this addon is built on and requires
- [pfUI](https://github.com/shagu/pfUI) by Shagu — optional skinning

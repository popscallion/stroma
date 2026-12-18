# stroma

Shared pieces for small, long-running macOS helpers that live in the background: a house style, a banner, a gauge pill,
a few helpers for logging and state, and a script that installs a per-user LaunchAgent. macOS 13 or later; Apple
frameworks and tools only (launchd, AppKit, plutil), no third-party code.

| Piece | What it is |
|---|---|
| `launchd/launchd-agent.sh` | Writes, loads, unloads and inspects one per-user LaunchAgent; each option is one launchd key. An installer calls it instead of writing a plist by hand. |
| `tokens/house.tokens.json` | The house style's shape, type and motion as design tokens (Design Tokens Format Module 2025.10). `swift tokens/generate.swift` writes them out as `Sources/Stroma/Tokens.swift` and `tokens/house.css` (CSS custom properties, `--stroma-…`); `--check` only reports whether those are current. Edit the JSON, never the outputs. |
| `Sources/Stroma/Style.swift` | The house style: tones (alert, notice), the green-amber-red scale (`Scale.color`), sizes and the banner font from the tokens. System colors and fonts, so dark mode and accessibility settings follow. |
| `Sources/Stroma/Banner.swift` | A banner at the top center of a screen that never takes the keyboard or the mouse. |
| `Sources/Stroma/Gauge.swift` | A gauge pill of one fixed size: frosted background, a colored part from the right, short text, an optional button in a window of its own (so only it takes clicks), VoiceOver announcements. Every change is animated (fades, a gliding fill, crossfades), halved under Reduce Motion. |
| `Sources/Stroma/Helper.swift` | `Log.line`, `StateFile` (one JSON file in `~/.config`), `Terse` (durations and countdowns), `Helper.run()` (a background app with no Dock icon). |

Used by [pupillary](https://github.com/popscallion/pupillary). Tests: `swift test`. Why it is built this way:
[`DESIGN.md`](DESIGN.md). How this is shared: [`PROPAGULE.md`](PROPAGULE.md).

## Use

In a Swift package:

```swift
dependencies: [.package(url: "https://github.com/popscallion/stroma", branch: "main")],
// …
.executableTarget(name: "yourhelper", dependencies: [.product(name: "Stroma", package: "stroma")]),
```

The LaunchAgent script on its own:

```bash
bash launchd/launchd-agent.sh install com.example.yourhelper --keep-alive --log ~/Library/Logs/yourhelper.log -- /path/to/binary
bash launchd/launchd-agent.sh uninstall com.example.yourhelper
```

The script's header lists every option; each maps to one launchd key, and nothing is added that is not asked for.

The house style on a web page: import `tokens/house.css` and use its custom properties
(`border-radius: var(--stroma-size-corner-radius)`). A Swift program that cannot depend on this package can copy
`Sources/Stroma/Tokens.swift` into its sources; it needs only AppKit.

## License

MIT-0 (`LICENSE`).

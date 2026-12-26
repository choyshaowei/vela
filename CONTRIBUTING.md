# Contributing to Vela

Thanks for helping. Bug reports, sensor values from other Macs, translations and code are all welcome, and everyone is
expected to follow the [code of conduct](CODE_OF_CONDUCT.md).

## Report a bug or ask for something

- **Bugs and wrong sensors:** use the [issue forms](https://github.com/choyshaowei/vela/issues/new/choose). Search first, in
  case it's already there.
- **Ideas and questions:** start a [discussion](https://github.com/choyshaowei/vela/discussions).
- **Security problems:** follow [SECURITY.md](SECURITY.md). Please don't open a public issue.

## Set up

You need an Apple silicon Mac with macOS 26 or later and Xcode 27. You don't need an Apple Developer account, because builds
are signed for your own Mac only.

1. Fork the repository on GitHub, then clone your fork.
2. Open `Vela.xcodeproj`, choose the **Vela** scheme and press Run. The app is named Vela Dev and keeps its own settings.

To sign Debug builds with your own certificate, create `Config/Local.xcconfig`, which git ignores:

```
CODE_SIGN_IDENTITY = Apple Development
DEVELOPMENT_TEAM = YOURTEAMID
```

Vela Dev installs its own fan helper. Remove it in Settings > Fans when you finish testing.

## How the code is organized

| Folder | Contents |
|---|---|
| `App` | The app itself: menu bar item, windows and actions |
| `Widgets` | The widget extension, which reads the Mac by itself because it is sandboxed |
| `FanHelper` | The small program that changes fan speeds. It runs as root |
| `Shared` | The text of the app and the widgets, ready to translate |
| `Packages/VelaKit/Sources/VelaCore` | Readings, settings, formatting and the sampler. No UI |
| `Packages/VelaKit/Sources/VelaSystem` | Everything that reads the Mac |
| `Packages/VelaKit/Sources/VelaUI` | Menu bar drawing, panel and Settings |

New files in these folders are added to the Xcode project automatically.

## Open a pull request

Only maintainers can push to this repository, so changes come from forks. For anything larger than a small fix, open an issue
or discussion first so we can agree on it.

1. Create a branch in your fork, such as `fix/network-width`.
2. Make one focused change, and add a test when behavior changes.
3. Run the checks:

   ```sh
   swift test --package-path Packages/VelaKit
   scripts/check_strings.py
   ```

   If the second command reports missing strings, run it again with `--fix`.
4. Give the pull request a title like `fix(panel): line up the values`. Start with `feat`, `fix`, `perf`, `docs`, `test`,
   `refactor`, `build`, `ci` or `chore`. The title decides the next version: merging a `fix` or `feat` publishes a release.
5. Open the pull request against `main` and fill in the template. Add screenshots in light and dark mode for visual changes.

Checks run once the pull request is marked ready for review, so use a draft while you're still working. A maintainer may need
to approve the run for your first contribution. Nothing merges without a maintainer's approval and passing
checks. Each pull request becomes one commit.

By contributing, you agree that your work is released under the [MIT license](LICENSE).

## Guidelines

- Readers return nil when a value isn't available. Vela says that a value is missing or estimated, and never crashes or
  makes one up.
- Keep readings cheap, because they run every few seconds all day.
- Don't add third-party dependencies or Intel code. macOS 28 won't open Intel code, and `scripts/check_architectures.sh`
  checks for it.
- Remove names, addresses and serial numbers from any sample output you add to a test.
- Don't copy code, tables or translations from other projects unless the license allows it and you add them to
  [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
- Take extra care with `FanHelper` and `VelaSystem/Fans`. That code runs as root and must always give the fans back to macOS.
  Say in the pull request which Mac you tested it on.

## Translating

Edit `Shared/Localizable.xcstrings` in Xcode, which lists every piece of text and shows what is missing. Write translations
yourself instead of copying them from another app, and check that the panel and Settings still fit.

## Adding a chip

Temperature sensor names are in `Packages/VelaKit/Sources/VelaSystem/Sensors/TemperatureKeys.swift`. Please say in the pull
request which Mac you tested, and what the values were when idle and under load.

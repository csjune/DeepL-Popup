# DeepL Popup

[![CI](https://github.com/csjune/DeepL-Popup/actions/workflows/ci.yml/badge.svg)](https://github.com/csjune/DeepL-Popup/actions/workflows/ci.yml)

A Windows tray app that translates selected text in a popup. Select text in any app, press **Ctrl+F9**, and the translation appears at the cursor. It is modeled on the DeepL desktop app's quick translate popup and uses the [DeepL API](https://www.deepl.com/pro-api).

> Unofficial project, not affiliated with or endorsed by DeepL SE. "DeepL" is a trademark of DeepL SE.

## Usage

You need Windows 11 (x64) and a DeepL API key (Free or Pro). Enter the key in Settings from the tray menu.

The interface is in English or Korean. It follows the Windows display language; you can pick one in Settings.

| Key | Action |
|---|---|
| Ctrl+F9 | Translate the selected text |
| Space | Choose the target language |
| Ctrl+C | Copy the translation and close |
| Enter, Ctrl+R | Replace the selection with the translation |
| Esc | Close |

The API key is stored in Windows Credential Manager, other settings in `%APPDATA%\DeepL Popup\settings.json`. Selected text is sent to the DeepL API.

## Build

Written in pure LLVM IR (zero CRT — links only against standard Windows OS DLLs) using [`lml`](https://github.com/lml-pkg/lml) and [`lml-pkg/std`](https://github.com/lml-pkg/std).

**Requirements:** [`lml`](https://github.com/lml-pkg/lml), LLVM (`clang`, `lld-link`, `llvm-readobj`), and Windows 10/11 SDK (`rc.exe`, `.lib`s).

```powershell
# Lint, test, and build release binary (build\deepl-popup.exe)
lml lint
lml test
lml build
```

English and Korean UI strings, messages, and 126 Korean language names are compiled into `ir/02_i18n_data.ll`. `tools\generate-icons.ps1` regenerates `assets\app.ico`, `assets\tray-light.ico`, and `assets\tray-dark.ico` and needs the [Galmuri14](https://github.com/quiple/galmuri) font installed.

GitHub Actions checks version metadata consistency, runs `lml lint` and `lml test`, builds the release binary, and verifies zero CRT DLL imports on every push. To release, update the version in `lml.json`, `deepl-popup.rc`, `ir/02_i18n_data.ll`, and `ir/05_platform_http.ll` and push a matching tag such as `v0.2.0`.

## License

[MIT](LICENSE).

The icon glyph is drawn with [Galmuri](https://github.com/quiple/galmuri) (SIL Open Font License 1.1).

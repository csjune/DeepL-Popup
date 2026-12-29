# DeepL Popup

[![CI](https://github.com/csjune/DeepL-Popup/actions/workflows/ci.yml/badge.svg)](https://github.com/csjune/DeepL-Popup/actions/workflows/ci.yml)

A Windows & Linux tray app that translates selected text in a popup. Select text in any app, press **Ctrl+F9** (Windows) or **Ctrl+F8** (Linux), and the translation appears at the cursor. It is modeled on the DeepL desktop app's quick translate popup and uses the [DeepL API](https://www.deepl.com/pro-api).

> Unofficial project, not affiliated with or endorsed by DeepL SE. "DeepL" is a trademark of DeepL SE.

## Usage

You need Windows 11 (x64) or Linux (x86_64, Wayland/X11 — tested on KDE Plasma 6 Wayland) and a DeepL API key (Free or Pro). Enter the key in Settings from the tray menu.

The interface is in English or Korean. It follows the OS display language (`LC_ALL`/`LC_MESSAGES`/`LANG` on Linux); you can pick one in Settings.

| Key | Action |
|---|---|
| Ctrl+F9 (Windows) / Ctrl+F8 (Linux) | Translate the selected text |
| Space | Choose the target language |
| Ctrl+C | Copy the translation and close |
| Enter, Ctrl+R | Replace the selection with the translation (auto-pastes via RemoteDesktop portal on Wayland, or copies with toast) |
| Esc | Close |

### Windows
The API key is stored in Windows Credential Manager, other settings in `%APPDATA%\DeepL Popup\settings.json`. Selected text is sent to the DeepL API.

### Linux (KDE Plasma 6 / Wayland & X11)
- **Tray & Shortcut**: Registers a `StatusNotifierItem` (`org.kde.StatusNotifierItem` + `com.canonical.dbusmenu`) tray icon and a global **Ctrl+F8** shortcut via `xdg-desktop-portal` (`GlobalShortcuts`; avoids KDE KWin's default `Ctrl+F9` Expose binding, Linux VT switch keys, and Shift-chord conflicts).
- **CLI & IPC**: Running `deepl-popup` again signals the running instance over `$XDG_RUNTIME_DIR/deepl-popup.sock`:
  - `deepl-popup --translate` / `-t`: Capture current selection and translate
  - `deepl-popup --settings`: Open the Settings window
  - `deepl-popup --quit`: Exit the background instance
  - `deepl-popup --version` / `-v`, `--help` / `-h`
  - You can also bind `deepl-popup --translate` to any desktop shortcut if your compositor does not support `xdg-desktop-portal` `GlobalShortcuts`.
- **Selection Capture & Replace**: Uses `xdg-desktop-portal` `RemoteDesktop` v2 keyboard portal (`persist_mode=2`, token saved in `$XDG_CONFIG_HOME/deepl-popup/rd_token`) together with native Wayland `ext_data_control_v1` / `zwlr_data_control_v1` (`libwayland-client`, no `wl-clipboard` required) to inject `Ctrl+C` (restoring the previous clipboard) and `Ctrl+V` for Replace. Falls back to Primary Selection / Clipboard / Klipper when RemoteDesktop permission is unavailable or declined.
- **API Key & Settings**: Checks `DEEPL_AUTH_KEY` first, then Secret Service (`org.freedesktop.secrets`, e.g. KWallet / GNOME Keyring), falling back to `$XDG_CONFIG_HOME/deepl-popup/api_key` (`0600`). Settings live in `$XDG_CONFIG_HOME/deepl-popup/settings.json` and autostart uses `$XDG_CONFIG_HOME/autostart/deepl-popup.desktop`.

## Build

Written in 100% pure LLVM IR using [`lml`](https://github.com/lml-pkg/lml), [`lml-pkg/lml-std`](https://github.com/lml-pkg/lml-std), and [`lml-pkg/lml-ext`](https://github.com/lml-pkg/lml-ext).

### Windows (zero-CRT — standard OS DLLs only)
**Requirements:** [`lml`](https://github.com/lml-pkg/lml), LLVM 23+ (`clang`, `lld-link`, `llvm-readobj`), and Windows 10/11 SDK (`rc.exe`, `.lib`s).

```powershell
# Lint, test, and build release binary (build\deepl-popup.exe)
lml lint
lml lint --abi --dev
lml test
lml build
```

### Linux (GTK3 + `lml-ext` + `lml/http` OpenSSL 3)
**Requirements:** [`lml`](https://github.com/lml-pkg/lml), LLVM 23+ (`clang`, `ld.lld`), and development libraries for GTK3, Wayland client, and OpenSSL 3.

```sh
# Ubuntu / Debian
sudo apt install clang libgtk-3-dev libwayland-dev libssl-dev

# Lint, test, and build release binary (build/deepl-popup)
lml lint
lml lint --abi --dev
lml test
lml build
```

English and Korean UI strings, messages, and 126 Korean language names are compiled into `ir/i18n_data.ll`. `tools\generate-icons.ps1` regenerates `assets\app.ico`, `assets\tray-light.ico`, and `assets\tray-dark.ico` and needs the [Galmuri14](https://github.com/quiple/galmuri) font installed.

GitHub Actions checks version metadata consistency, runs `lml lint` and `lml test`, builds the release binary on Windows and Linux, and verifies zero CRT DLL imports on Windows on every push. To release, update the version in `lml.json`, `deepl-popup.rc`, `ir/i18n_data.ll`, `ir/platform_http.ll`, `ir/http_linux_app.ll`, and `ir/tray_main_linux.ll` and push a matching tag such as `v0.4.0`.

## License

[MIT](LICENSE).

The icon glyph is drawn with [Galmuri](https://github.com/quiple/galmuri) (SIL Open Font License 1.1).

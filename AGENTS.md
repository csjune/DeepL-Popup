# AGENTS.md — `DeepL-Popup` Project Rules

## Versioning

- When updating `lml` (including `lml-std` / `lml-ext` dependencies), bump the **patch** version (`MAJOR.MINOR.PATCH`, e.g., `0.4.0` -> `0.4.1`).
- Keep the version (and external array lengths when display format changes between `vM.m` and `vM.m.p`) synchronized across all places:
  1. `lml.json` (`"version"`)
  2. `deepl-popup.rc` (`FILEVERSION`, `PRODUCTVERSION`, `FileVersion`, `ProductVersion`)
  3. `ir/i18n_data.ll` (`@s_dp_ver`, `@s_dp_app_ver`, `@s_dp_tray_tip`)
  4. `ir/platform_http.ll` (`@w_ua`)
  5. `ir/settings.ll` & `ir/settings_linux.ll` (`@s_dp_app_ver` external array length)
  6. `ir/tray_main.ll` (`@s_dp_tray_tip` external array length)
  7. `ir/http_linux_app.ll` (`@s_ua`)
  8. `ir/tray_main_linux.ll` (`@s_tray_tip_u8`, `@s_ver_out`, `@s_help_out`)

## Source Headers

- Do not repeat `zero-CRT` / `zero-libc` labels in individual source file headers (keep that in `README.md` and the repository description only).

## Verification

- Run `lml lint`, `lml lint --abi --dev` (for both `--target windows-x64` and `--target linux-x64`), `lml test`, and `lml build` (and verify Linux IR modules with `clang --target=x86_64-unknown-linux-gnu -c` when working on Windows).

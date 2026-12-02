use std::env;
use std::fs;
use std::path::Path;

fn main() {
    println!("cargo:rerun-if-changed=build.rs");
    rerun_if_tree_changed(Path::new("ui"));
    rerun_if_tree_changed(Path::new("assets"));
    rerun_if_tree_changed(Path::new("lang"));

    if env::var("CARGO_CFG_TARGET_OS").as_deref() == Ok("windows") {
        let mut resource = winresource::WindowsResource::new();
        resource
            .set_icon("assets/app.ico")
            .set("FileDescription", "DeepL Popup")
            .set("ProductName", "DeepL Popup")
            .set("LegalCopyright", "Unofficial DeepL client");
        resource
            .compile()
            .expect("failed to compile Windows resources");
    }

    // English is the source language; the catalogs in lang/ are built into the
    // executable. Strings are matched without a context, so the same text has
    // one translation wherever it appears.
    let config = slint_build::CompilerConfiguration::new()
        .with_bundled_translations("lang")
        .with_default_translation_context(slint_build::DefaultTranslationContext::None);
    slint_build::compile_with_config("ui/app.slint", config).expect("failed to compile Slint UI");
}

fn rerun_if_tree_changed(dir: &Path) {
    println!("cargo:rerun-if-changed={}", dir.display());
    let Ok(entries) = fs::read_dir(dir) else {
        return;
    };
    let mut paths = entries
        .filter_map(Result::ok)
        .map(|entry| entry.path())
        .collect::<Vec<_>>();
    paths.sort();
    for path in paths {
        if path.is_dir() {
            rerun_if_tree_changed(&path);
        } else {
            println!("cargo:rerun-if-changed={}", path.display());
        }
    }
}

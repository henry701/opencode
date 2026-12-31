//! Fork: Console Do Not Track and explicit opt-in checks shared by desktop network surfaces.

/// True for the boolean spellings used by OpenCode environment switches.
pub fn env_truthy(name: &str) -> bool {
    #[cfg(not(target_arch = "wasm32"))]
    {
        std::env::var(name).ok().is_some_and(|value| {
            let value = value.trim();
            value == "1" || value.eq_ignore_ascii_case("true")
        })
    }
    #[cfg(target_arch = "wasm32")]
    {
        let _ = name;
        false
    }
}

/// Console Do Not Track (https://consoledonottrack.com/).
pub fn do_not_track() -> bool {
    env_truthy("DO_NOT_TRACK")
}

/// Explicit opt-in for an outbound surface that is disabled by default in this fork.
pub fn opt_in(name: &str) -> bool {
    !do_not_track() && env_truthy(name)
}

//! Cross-platform YouTube Music core shared by desktop (`ytm-desktop`) and mobile (`ytm-bridge`).

#[macro_use]
pub mod i18n;
pub mod cache;
pub mod innertube;
pub mod jsc;
pub mod lastfm;
pub mod link;
pub mod listenbrainz;
pub mod locale;
pub mod lyrics;
pub mod lyrics_cache;
pub mod model;
pub mod playback;
pub mod proxy;
pub mod scrobble_store;
#[cfg(test)]
pub mod scrobble_tests;
pub mod sponsorblock;
pub mod translate;
pub mod vault;
pub mod webmusic;
pub mod ytm;
pub mod ytmapi;

/// Milliseconds since 1970, by the system clock (0 should it be set before then).
pub fn unix_ms() -> u64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map_or(0, |d| d.as_millis() as u64)
}

/// Seconds since 1970, by the system clock.
pub fn unix_secs() -> u64 {
    unix_ms() / 1000
}

//! Links to YouTube Music and YouTube, pasted into the app, to a jam or a shared theme,
//! and to songs on other music services (`elsewhere`).

use crate::model::Target;

/// What a link to another music service names.
#[derive(Clone, Debug, PartialEq)]
pub enum ElsewhereItem {
    SpotifyTrack(String),
    SpotifyAlbum(String),
    /// `country`: the store the link is from, as ids can differ between them.
    AppleSong { id: String, country: String },
    AppleAlbum { id: String, country: String },
    Shazam(String),
    TikTokVideo { user: String, id: String },
    /// A TikTok sound, by the name in its link: its page doesn't say more without a browser.
    TikTokSound(String),
    /// A short link, which only says what it stands for when it's asked.
    Short(String),
}

impl ElsewhereItem {
    pub fn album(&self) -> bool {
        matches!(self, Self::SpotifyAlbum(_) | Self::AppleAlbum { .. })
    }
}

/// The app's own URL schemes: its name, and the one it had before.
pub const SCHEMES: [&str; 2] = ["aeri", "ytm-rs"];
/// The website's page that share links go to, and where it was before.
const JAM_PAGES: [&str; 2] = ["aerimusic.app/jam", "grapedjuice.github.io/ytm-rs/jam"];

/// Whether a link's scheme (any case) is one of the app's own.
pub fn own_scheme(scheme: &str) -> bool {
    SCHEMES.iter().any(|s| scheme.eq_ignore_ascii_case(s))
}

#[derive(Clone, Debug, PartialEq)]
pub enum Link {
    /// A song or video, perhaps as one of a playlist's; `start`: the seconds in it starts at.
    Song { id: String, list: Option<String>, start: Option<u32> },
    Page(Target),
    /// An artist credited without a profile on an album row. Resolve it from that song.
    /// `ask`: which click this is (`App::open_link` numbers them), so an answer to an
    /// earlier click on the same credit isn't taken for this one's.
    SongArtist { video_id: String, name: String, ask: u64 },
    /// Only YouTube Music knows what this address stands for (`ytm::resolve`).
    Resolve(String),
    /// A jam's code.
    Jam(String),
    /// A shared theme's id (`themes_site::theme_link`).
    Theme(String),
    /// A song or album on another music service, found on YouTube Music by its details.
    Elsewhere(ElsewhereItem),
    /// A Spotify playlist's id, for the transfer.
    SpotifyPlaylist(String),
}

/// Room codes: no 0/O, 1/I/L, so they survive being read out loud.
pub const JAM_ALPHABET: &str = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
pub const JAM_CODE_LEN: usize = 6;

/// `code` cleaned up (case, spaces, dashes) if it's a valid room code: the 6 characters
/// themselves, or Morphe Music's 8-character form of them, `JM` in front (`JMAB-C234`).
pub fn normalize_jam_code(code: &str) -> Option<String> {
    let c: String = code.chars().filter(|c| !c.is_whitespace() && *c != '-').collect::<String>().to_ascii_uppercase();
    let key = if c.len() == JAM_CODE_LEN + 2 { c.strip_prefix("JM")? } else { &c };
    (key.len() == JAM_CODE_LEN && key.chars().all(|ch| JAM_ALPHABET.contains(ch))).then(|| key.to_owned())
}

/// The room code in a jam link: `aeri://jam/CODE[/]` (or `ytm-rs://`) or the https share link with `?c=CODE`.
pub fn parse_jam(arg: &str) -> Option<String> {
    let arg = arg.trim().trim_matches('"');
    let (scheme, rest) = arg.split_once("://")?;
    let rest = rest.split('#').next().unwrap_or("");
    if own_scheme(scheme) {
        let (path, query) = rest.split_once('?').unwrap_or((rest, ""));
        let path = path.trim_end_matches('/');
        let (host, code) = path.split_once('/').unwrap_or((path, ""));
        if !host.eq_ignore_ascii_case("jam") {
            return None;
        }
        if !code.is_empty() {
            return normalize_jam_code(code);
        }
        return jam_query_param(query, "c").and_then(normalize_jam_code);
    }
    if scheme.eq_ignore_ascii_case("https") || scheme.eq_ignore_ascii_case("http") {
        let (path, query) = rest.split_once('?')?;
        let lower = path.to_ascii_lowercase();
        let path = lower.trim_end_matches('/').trim_end_matches("/index.html");
        if !JAM_PAGES.contains(&path) {
            return None;
        }
        return jam_query_param(query, "c").and_then(normalize_jam_code);
    }
    None
}

pub fn valid_theme_id(id: &str) -> bool {
    let b = id.as_bytes();
    let plain = |c: u8| c.is_ascii_lowercase() || c.is_ascii_digit();
    let device = matches!(id, "con" | "prn" | "aux" | "nul")
        || (b.len() == 4 && (id.starts_with("com") || id.starts_with("lpt")) && b[3].is_ascii_digit());
    (3..=40).contains(&b.len())
        && plain(b[0])
        && plain(b[b.len() - 1])
        && b.iter().all(|&c| plain(c) || c == b'-')
        && !device
}

fn theme_link(word: &str) -> Option<String> {
    const SITE: &str = "https://themes.aerimusic.app";
    #[cfg(test)]
    let base: Option<&str> = Some("https://themes.example");
    #[cfg(not(test))]
    let base: Option<&str> = {
        static URL: std::sync::OnceLock<Option<String>> = std::sync::OnceLock::new();
        URL.get_or_init(|| {
            std::env::var("YTM_THEMES_URL")
                .ok()
                .map(|u| u.trim().trim_end_matches('/').to_owned())
                .filter(|u| u.starts_with("https://") || u.starts_with("http://"))
        })
        .as_deref()
    };
    let word = word.trim().trim_matches('"');
    let (scheme, rest) = word.split_once("://")?;
    let rest = rest.split(['?', '#']).next().unwrap_or("");
    let (host, path) = rest.split_once('/')?;
    let id = if own_scheme(scheme) {
        host.eq_ignore_ascii_case("theme").then_some(path)?
    } else {
        let ours = [Some(SITE), base]
            .iter()
            .flatten()
            .filter_map(|b| b.split_once("://"))
            .any(|(s, h)| scheme.eq_ignore_ascii_case(s) && host.eq_ignore_ascii_case(h));
        ours.then_some(path)?.strip_prefix("theme/")?
    };
    let id = id.strip_suffix('/').unwrap_or(id);
    valid_theme_id(id).then(|| id.to_owned())
}

/// The link in `host`, `path` and `query` (`link::parse` has checked the scheme and
/// dropped "www." and "m." from the host), if it's one of these services'.
pub fn parse_elsewhere(host: &str, path: &str, query: &str) -> Option<Link> {
    let parts: Vec<&str> = path.split('/').filter(|p| !p.is_empty()).collect();
    let param = |name: &str| query.split('&').find_map(|p| p.strip_prefix(name)?.strip_prefix('='));
    let item = match host {
        "open.spotify.com" => {
            let parts: Vec<&str> = parts.into_iter().filter(|p| !p.starts_with("intl-") && *p != "embed").collect();
            match parts[..] {
                ["track", id] if spotify_id(id) => ElsewhereItem::SpotifyTrack(id.to_owned()),
                ["album", id] if spotify_id(id) => ElsewhereItem::SpotifyAlbum(id.to_owned()),
                ["playlist", id] if spotify_id(id) => return Some(Link::SpotifyPlaylist(id.to_owned())),
                _ => return None,
            }
        }
        "spotify.link" => match parts[..] {
            [code] if short_code(code) => ElsewhereItem::Short(format!("https://spotify.link/{code}")),
            _ => return None,
        },
        "music.apple.com" | "geo.music.apple.com" => {
            let (country, rest) = match parts.split_first() {
                Some((cc, rest)) if cc.len() == 2 && cc.bytes().all(|b| b.is_ascii_alphabetic()) => (cc.to_ascii_lowercase(), rest),
                _ => ("us".to_owned(), &parts[..]),
            };
            let id = rest.last().filter(|id| digits(id) && rest.len() <= 3)?.to_string();
            match *rest.first()? {
                "song" => ElsewhereItem::AppleSong { id, country },
                "album" => match param("i").filter(|i| digits(i)) {
                    Some(song) => ElsewhereItem::AppleSong { id: song.to_owned(), country },
                    None => ElsewhereItem::AppleAlbum { id, country },
                },
                _ => return None,
            }
        }
        "shazam.com" => {
            let rest = match parts.split_first() {
                Some((lang, rest)) if !matches!(*lang, "song" | "track") && lang.len() <= 5 && lang.bytes().all(|b| b.is_ascii_alphabetic() || b == b'-') => rest,
                _ => &parts[..],
            };
            match rest {
                [kind, id, ..] if matches!(*kind, "song" | "track") && digits(id) => ElsewhereItem::Shazam((*id).to_owned()),
                _ => return None,
            }
        }
        "tiktok.com" => match parts[..] {
            [user, "video", id] if user.strip_prefix('@').is_some_and(handle) && digits(id) => {
                ElsewhereItem::TikTokVideo { user: user[1..].to_owned(), id: id.to_owned() }
            }
            ["music", slug] => ElsewhereItem::TikTokSound(sound_name(slug)?),
            ["t", code] if short_code(code) => ElsewhereItem::Short(format!("https://www.tiktok.com/t/{code}/")),
            _ => return None,
        },
        "vm.tiktok.com" | "vt.tiktok.com" => match parts[..] {
            [code] if short_code(code) => ElsewhereItem::Short(format!("https://{host}/{code}/")),
            _ => return None,
        },
        _ => return None,
    };
    Some(Link::Elsewhere(item))
}

fn digits(s: &str) -> bool {
    !s.is_empty() && s.len() <= 20 && s.bytes().all(|b| b.is_ascii_digit())
}

fn spotify_id(s: &str) -> bool {
    s.len() == 22 && s.bytes().all(|b| b.is_ascii_alphanumeric())
}

fn short_code(s: &str) -> bool {
    (4..=32).contains(&s.len()) && s.bytes().all(|b| b.is_ascii_alphanumeric())
}

fn handle(s: &str) -> bool {
    (1..=40).contains(&s.len()) && s.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'_' || b == b'.')
}

fn sound_name(slug: &str) -> Option<String> {
    let (name, id) = slug.rsplit_once('-')?;
    if !digits(id) {
        return None;
    }
    let (name, _) = url::form_urlencoded::parse(name.as_bytes()).next()?;
    let name = name.replace('-', " ");
    let name = name.split_whitespace().collect::<Vec<_>>().join(" ");
    (!name.is_empty()).then_some(name)
}

fn jam_query_param<'a>(query: &'a str, name: &str) -> Option<&'a str> {
    query.split('&').find_map(|kv| {
        let (k, v) = kv.split_once('=').unwrap_or((kv, ""));
        (k == name).then_some(v)
    })
}

/// The first link in `text`.
pub fn parse(text: &str) -> Option<Link> {
    text.split_whitespace().find_map(parse_one)
}

/// The first link pasted among `events`.
#[cfg(feature = "egui")]
pub fn pasted(events: &[egui::Event]) -> Option<Link> {
    events.iter().find_map(|e| if let egui::Event::Paste(text) = e { parse(text) } else { None })
}

fn parse_one(word: &str) -> Option<Link> {
    let word = word.trim_matches(['<', '>', '(', ')', '"', '\'', ',', '.', '!', ';']);
    if let Some(code) = parse_jam(word) {
        return Some(Link::Jam(code));
    }
    if let Some(id) = theme_link(word) {
        return Some(Link::Theme(id));
    }
    let rest = match word.split_once("://") {
        Some((scheme, rest)) => (scheme.eq_ignore_ascii_case("https") || scheme.eq_ignore_ascii_case("http")).then_some(rest)?,
        None => word,
    };
    let rest = rest.split('#').next()?;
    let (address, query) = rest.split_once('?').unwrap_or((rest, ""));
    let (host, path) = address.split_once('/')?;
    let host = host.to_ascii_lowercase();
    let host = host.strip_prefix("www.").or(host.strip_prefix("m.")).unwrap_or(&host);
    if let Some(link) = parse_elsewhere(host, path, query) {
        return Some(link);
    }
    let mut path = path.split('/');
    let (first, second) = (path.next()?, path.next().unwrap_or(""));
    let param = |name: &str| query.split('&').find_map(|p| p.strip_prefix(name)?.strip_prefix('='));
    let list = param("list").filter(|id| is_id(id));
    let start = param("t").and_then(seconds);
    match (host, first) {
        ("youtu.be", id) => song(id, list, start),
        ("youtube.com" | "music.youtube.com", "watch") if param("v").is_some() => song(param("v")?, list, start),
        ("youtube.com" | "music.youtube.com", "watch" | "playlist") => list.map(playlist),
        ("youtube.com" | "music.youtube.com", "shorts" | "live" | "embed") => song(second, None, start),
        ("youtube.com" | "music.youtube.com", "browse" | "channel") => page(second).map(Link::Page),
        ("youtube.com" | "music.youtube.com", handle) if handle.len() > 1 && handle.starts_with('@') => Some(Link::Resolve(format!("https://music.youtube.com/{handle}"))),
        _ => None,
    }
}

/// The page of a browse id.
pub fn page(id: &str) -> Option<Target> {
    if !is_id(id) {
        return None;
    }
    let owned = id.to_owned();
    match id {
        _ if id.starts_with("MPRE") => Some(Target::Album(owned)),
        _ if id.starts_with("UC") => Some(Target::Artist(owned)),
        _ if id.starts_with("MPSP") => Some(Target::Playlist(owned)),
        _ => id.strip_prefix("VL").map(|list| Target::Playlist(list.to_owned())),
    }
}

/// What a playlist's id is a link to.
pub fn playlist(id: &str) -> Link {
    // An album's own list.
    if id.starts_with("OLAK5uy_") {
        return Link::Resolve(format!("https://music.youtube.com/playlist?list={id}"));
    }
    Link::Page(Target::Playlist(id.strip_prefix("VL").unwrap_or(id).to_owned()))
}

/// A link's start time, as YouTube writes it: `90`, `90s`, `1m30s`, `1h2m3s`.
fn seconds(t: &str) -> Option<u32> {
    let (mut rest, mut total) = (t, 0u32);
    for (unit, scale) in [('h', 3600), ('m', 60), ('s', 1)] {
        if let Some((n, after)) = rest.split_once(unit) {
            total = total.checked_add(n.parse::<u32>().ok()?.checked_mul(scale)?)?;
            rest = after;
        }
    }
    if !rest.is_empty() {
        total = total.checked_add(rest.parse().ok()?)?;
    }
    (total > 0).then_some(total)
}

fn song(id: &str, list: Option<&str>, start: Option<u32>) -> Option<Link> {
    // Radios and mixes (other RD lists) and Liked Music are whoever's copied the link.
    let list = list.filter(|l| ["PL", "OLAK5uy_", "RDCLAK5uy_"].iter().any(|kind| l.starts_with(kind)));
    (id.len() == 11 && is_id(id)).then(|| Link::Song { id: id.to_owned(), list: list.map(str::to_owned), start })
}

fn is_id(s: &str) -> bool {
    !s.is_empty() && s.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'-' || b == b'_')
}

#[cfg(test)]
mod tests {
    use super::*;

    fn song_link(id: &str, list: Option<&str>) -> Option<Link> {
        Some(Link::Song { id: id.into(), list: list.map(str::to_owned), start: None })
    }

    #[test]
    fn songs_and_videos() {
        for url in [
            "https://music.youtube.com/watch?v=lYBUbBu4W08",
            "https://music.youtube.com/watch?si=abc&v=lYBUbBu4W08&feature=share#x",
            "http://www.youtube.com/watch?v=lYBUbBu4W08&t=",
            "HTTPS://M.YouTube.com/watch?v=lYBUbBu4W08",
            "youtu.be/lYBUbBu4W08?si=abc",
            "https://www.youtube.com/shorts/lYBUbBu4W08",
            "https://youtube.com/live/lYBUbBu4W08?feature=share",
            "  <https://youtu.be/lYBUbBu4W08>\n",
            "listen to this: https://youtu.be/lYBUbBu4W08, it's good",
        ] {
            assert_eq!(parse(url), song_link("lYBUbBu4W08", None), "{url}");
        }
    }

    #[test]
    fn a_song_keeps_the_playlist_its_link_names_but_not_a_radio() {
        assert_eq!(parse("https://music.youtube.com/watch?v=lYBUbBu4W08&list=PLabc_-1"), song_link("lYBUbBu4W08", Some("PLabc_-1")));
        assert_eq!(parse("https://youtu.be/lYBUbBu4W08?list=OLAK5uy_abc"), song_link("lYBUbBu4W08", Some("OLAK5uy_abc")));
        for list in ["RDAMVMlYBUbBu4W08", "RDMM", "LM", "PL%2F..", ""] {
            assert_eq!(parse(&format!("https://music.youtube.com/watch?v=lYBUbBu4W08&list={list}")), song_link("lYBUbBu4W08", None), "{list}");
        }
    }

    #[test]
    fn a_song_starts_where_its_link_says() {
        let at = |url: &str| match parse(url) {
            Some(Link::Song { start, .. }) => start,
            other => panic!("{url}: {other:?}"),
        };
        assert_eq!(at("https://youtu.be/lYBUbBu4W08?t=90"), Some(90));
        assert_eq!(at("https://youtu.be/lYBUbBu4W08?si=abc&t=90s"), Some(90));
        assert_eq!(at("https://music.youtube.com/watch?v=lYBUbBu4W08&t=1m30s"), Some(90));
        assert_eq!(at("https://www.youtube.com/watch?v=lYBUbBu4W08&t=1h2m3s&list=PLabc"), Some(3723));
        assert_eq!(at("https://www.youtube.com/shorts/lYBUbBu4W08?t=5"), Some(5));
        for t in ["", "0", "0s", "abc", "1x", "1s1m", "m", "-5", "99999999999"] {
            assert_eq!(at(&format!("https://youtu.be/lYBUbBu4W08?t={t}")), None, "{t}");
        }
    }

    #[test]
    fn pages() {
        let page = |t| Some(Link::Page(t));
        assert_eq!(parse("https://music.youtube.com/playlist?list=PLabc&si=x"), page(Target::Playlist("PLabc".into())));
        assert_eq!(parse("https://music.youtube.com/playlist?list=VLPLabc"), page(Target::Playlist("PLabc".into())));
        assert_eq!(parse("https://www.youtube.com/watch?list=PLabc"), page(Target::Playlist("PLabc".into())));
        assert_eq!(parse("https://music.youtube.com/browse/VLPLabc"), page(Target::Playlist("PLabc".into())));
        assert_eq!(parse("https://music.youtube.com/browse/MPREb_abc"), page(Target::Album("MPREb_abc".into())));
        assert_eq!(parse("https://music.youtube.com/channel/UCabc"), page(Target::Artist("UCabc".into())));
    }

    #[test]
    fn addresses_to_resolve() {
        let resolve = |s: &str| Some(Link::Resolve(s.into()));
        assert_eq!(parse("https://www.youtube.com/@RickAstleyYT/videos"), resolve("https://music.youtube.com/@RickAstleyYT"));
        assert_eq!(parse("https://music.youtube.com/playlist?list=OLAK5uy_abc"), resolve("https://music.youtube.com/playlist?list=OLAK5uy_abc"));
    }

    #[test]
    fn jams() {
        assert_eq!(parse("aeri://jam/ABC234"), Some(Link::Jam("ABC234".into())));
        assert_eq!(parse("join me: https://aerimusic.app/jam/?c=abc234."), Some(Link::Jam("ABC234".into())));
        assert_eq!(parse("ytm-rs://jam/ABC234"), Some(Link::Jam("ABC234".into())));
        assert_eq!(parse("https://grapedjuice.github.io/ytm-rs/jam/?c=abc234"), Some(Link::Jam("ABC234".into())));
    }

    #[test]
    fn themes() {
        let theme = |id: &str| Some(Link::Theme(id.into()));
        assert_eq!(parse("aeri://theme/midnight-drive"), theme("midnight-drive"));
        assert_eq!(parse("ytm-rs://theme/midnight-drive"), theme("midnight-drive"));
        assert_eq!(parse("try this one: <https://themes.example/theme/midnight-drive?ref=share>."), theme("midnight-drive"));
        for other in ["aeri://theme/Midnight", "aeri://show", "ytm-rs://theme/Midnight", "ytm-rs://theme/../x", "ytm-rs://show", "ytm-rs://room/ABC234", "https://evil.example/theme/midnight-drive"] {
            assert_eq!(parse(other), None, "{other}");
        }
        // A jam's link is still a jam's.
        assert_eq!(parse("ytm-rs://jam/ABC234"), Some(Link::Jam("ABC234".into())));
    }

    #[cfg(feature = "egui")]
    #[test]
    fn a_link_among_what_was_pasted() {
        let paste = |t: &str| egui::Event::Paste(t.into());
        assert_eq!(pasted(&[paste("some words"), egui::Event::Copy, paste("see youtu.be/lYBUbBu4W08")]), song_link("lYBUbBu4W08", None));
        assert_eq!(pasted(&[paste("some words"), egui::Event::Text("youtu.be/lYBUbBu4W08".into())]), None);
        assert_eq!(parse("listen to this: https://youtu.be/lYBUbBu4W08!"), song_link("lYBUbBu4W08", None));
    }

    #[test]
    fn anything_else_is_a_search() {
        for text in [
            "",
            "never gonna give you up",
            "youtube.com",
            "https://music.youtube.com/",
            "https://music.youtube.com/watch?v=tooshort",
            "https://music.youtube.com/watch?v=lYBUbBu4W0%2F",
            "https://music.youtube.com/browse/FEmusic_home",
            "https://music.youtube.com/channel/UC../x",
            "https://music.youtube.com/@",
            "https://youtube.com.evil.example/watch?v=lYBUbBu4W08",
            "https://evil.example/music.youtube.com/watch?v=lYBUbBu4W08",
            "https://user@evil.example/watch?v=lYBUbBu4W08",
            "ftp://music.youtube.com/watch?v=lYBUbBu4W08",
            "file:///music.youtube.com/watch?v=lYBUbBu4W08",
        ] {
            assert_eq!(parse(text), None, "{text}");
        }
    }
}

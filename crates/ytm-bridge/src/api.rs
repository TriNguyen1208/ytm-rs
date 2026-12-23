//! Flutter-facing Rust API (`flutter_rust_bridge` v2) backed by `ytm-core`.

use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex, OnceLock};

use serde::{Deserialize, Serialize};
use tokio::runtime::Runtime;
use ytm_core::lyrics::{self, LyricsSet, Provider};
use ytm_core::model::{self, ArtistPage, Card, Chip, Collection, Link, Shelf, ShelfKind, Target, Thumb, Track};
use ytm_core::{cache, jsc, locale, playback, proxy, sponsorblock, translate, ytm, ytmapi};

static RUNTIME: OnceLock<Runtime> = OnceLock::new();
static CORE: OnceLock<Arc<MobileCore>> = OnceLock::new();

fn rt() -> &'static Runtime {
    RUNTIME.get_or_init(|| {
        tokio::runtime::Builder::new_multi_thread()
            .enable_all()
            .thread_name("ytm-mobile-rt")
            .build()
            .expect("failed to build tokio runtime")
    })
}

fn core() -> anyhow::Result<&'static Arc<MobileCore>> {
    CORE.get().ok_or_else(|| anyhow::anyhow!("ytm-core not initialized; call init_app first"))
}

struct MobileCore {
    data_dir: PathBuf,
    api: Arc<ytmapi::Api>,
    http: reqwest::Client,
    jsc: Arc<jsc::Solver>,
    lyrics: lyrics::Client,
    translate: translate::Client,
    downloads: Mutex<HashMap<String, DownloadedEntry>>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
struct DownloadedEntry {
    track: TrackDto,
    file_path: String,
    duration_ms: u64,
    is_opus: bool,
    downloaded_at: u64,
}

impl MobileCore {
    fn new(data_dir: PathBuf, language: Option<String>) -> anyhow::Result<Self> {
        std::fs::create_dir_all(&data_dir)?;
        std::fs::create_dir_all(data_dir.join("downloads"))?;
        ytm_core::i18n::init(language.as_deref());
        proxy::init(&data_dir);
        let http = proxy::http();
        let api = Arc::new(ytmapi::Api::new(&data_dir));
        let jsc = Arc::new(jsc::Solver::new(&data_dir));
        let lyrics = lyrics::Client::new(http.clone(), &data_dir);
        let translate = translate::Client::new(http.clone(), &data_dir);
        let downloads = Self::load_downloads(&data_dir);
        Ok(Self {
            data_dir,
            api,
            http,
            jsc,
            lyrics,
            translate,
            downloads: Mutex::new(downloads),
        })
    }

    fn downloads_index(data_dir: &Path) -> PathBuf {
        data_dir.join("mobile_downloads.json")
    }

    fn load_downloads(data_dir: &Path) -> HashMap<String, DownloadedEntry> {
        let path = Self::downloads_index(data_dir);
        let Ok(bytes) = std::fs::read(path) else {
            return HashMap::new();
        };
        let mut map: HashMap<String, DownloadedEntry> = serde_json::from_slice(&bytes).unwrap_or_default();
        let before = map.len();
        map.retain(|_, entry| {
            let p = Path::new(&entry.file_path);
            if is_valid_downloaded_file(p) {
                true
            } else {
                // Clean up corrupt/partial files (e.g. .m3u8 text accidentally saved as .m4a).
                let _ = std::fs::remove_file(p);
                false
            }
        });
        if map.len() != before
            && let Ok(cleaned) = serde_json::to_vec_pretty(&map)
        {
            let _ = std::fs::write(Self::downloads_index(data_dir), cleaned);
        }
        map
    }

    fn save_downloads(&self, map: &HashMap<String, DownloadedEntry>) -> anyhow::Result<()> {
        let path = Self::downloads_index(&self.data_dir);
        let tmp = path.with_extension("json.tmp");
        let bytes = serde_json::to_vec_pretty(map)?;
        std::fs::write(&tmp, bytes)?;
        std::fs::rename(tmp, path)?;
        Ok(())
    }
}

async fn run_on_rt<F, T>(fut: F) -> anyhow::Result<T>
where
    F: std::future::Future<Output = anyhow::Result<T>> + Send + 'static,
    T: Send + 'static,
{
    rt().spawn(fut)
        .await
        .map_err(|e| anyhow::anyhow!("runtime task failed: {e}"))?
}

// ------------------------------------------------------------------------- DTOs

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct ThumbDto {
    pub url: String,
    pub width: u32,
    pub height: u32,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct LinkDto {
    pub name: String,
    pub id: Option<String>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct TrackDto {
    pub id: String,
    pub title: String,
    pub artists: Vec<LinkDto>,
    pub album: Option<LinkDto>,
    pub duration_secs: Option<u32>,
    pub thumbs: Vec<ThumbDto>,
    pub track_nr: Option<u16>,
    pub plays: Option<u64>,
    pub music_video: bool,
    pub video: bool,
    pub explicit: bool,
    pub stands_for: Option<String>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub enum TargetDto {
    Song { track: TrackDto },
    Album { id: String },
    Playlist { id: String },
    Artist { id: String },
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct CardDto {
    pub title: String,
    pub subtitle: String,
    pub thumbs: Vec<ThumbDto>,
    pub target: TargetDto,
    pub round: bool,
    pub links: Vec<LinkDto>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct ShelfDto {
    pub title: String,
    pub strapline: Option<String>,
    pub strap_thumb: Option<String>,
    pub own: bool,
    pub is_songs: bool,
    pub song_rows: usize,
    pub cards: Vec<CardDto>,
    pub tracks: Vec<TrackDto>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct ChipDto {
    pub title: String,
    pub params: Option<String>,
    pub selected: bool,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct HomeFeedDto {
    pub chips: Vec<ChipDto>,
    pub shelves: Vec<ShelfDto>,
    pub continuation: Option<String>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct MoodDto {
    pub title: String,
    pub params: String,
    pub color: u32,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct MoodGroupDto {
    pub title: String,
    pub moods: Vec<MoodDto>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct MoodPageDto {
    pub params: String,
    pub title: String,
    pub shelves: Vec<ShelfDto>,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub enum SearchFilterDto {
    Songs,
    Videos,
    Albums,
    Artists,
    Playlists,
    Community,
    Podcasts,
    Episodes,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct SuggestionDto {
    pub text: String,
    pub forget_token: Option<String>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct SuggestionsDto {
    pub suggestions: Vec<SuggestionDto>,
    pub hits: Vec<CardDto>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct SearchResultDto {
    pub tracks: Vec<TrackDto>,
    pub cards: Vec<CardDto>,
    pub continuation: Option<String>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct CollectionDto {
    pub id: String,
    pub is_album: bool,
    pub save_id: Option<String>,
    pub title: String,
    pub subtitle: String,
    pub artists: Vec<LinkDto>,
    pub description: Option<String>,
    pub thumbs: Vec<ThumbDto>,
    pub tracks: Vec<TrackDto>,
    pub count: Option<u64>,
    pub owned: bool,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct ArtistPageDto {
    pub id: String,
    pub name: String,
    pub banner: Vec<ThumbDto>,
    pub subscribers: Option<u64>,
    pub subscribed: bool,
    pub channel_id: Option<String>,
    pub description: Option<String>,
    pub top_songs: Vec<TrackDto>,
    pub top_playlist: Option<String>,
    pub albums: Vec<CardDto>,
    pub videos: Vec<CardDto>,
    pub library: Vec<CardDto>,
    pub playlists: Vec<CardDto>,
    pub similar: Vec<CardDto>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct LibraryDto {
    pub playlists: Vec<CardDto>,
    pub albums: Vec<CardDto>,
    pub podcasts: Vec<CardDto>,
    pub artists: Vec<CardDto>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct AccountInfoDto {
    pub name: Option<String>,
    pub avatar_url: Option<String>,
    pub is_premium: bool,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct ChannelInfoDto {
    pub name: String,
    pub handle: Option<String>,
    pub has_channel: bool,
    pub page_id: Option<String>,
    pub active: bool,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct StreamUrlDto {
    pub url: String,
    pub user_agent: String,
    pub duration_ms: u64,
    pub loudness_db: Option<f32>,
    pub is_opus: bool,
    pub is_hls: bool,
    pub local_path: Option<String>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct LyricPartDto {
    pub start_ms: i32,
    pub duration_ms: i32,
    pub text: String,
    pub is_background: bool,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct LyricLineDto {
    pub start_ms: i32,
    pub duration_ms: i32,
    pub text: String,
    pub parts: Vec<LyricPartDto>,
    pub instrumental: bool,
    pub romanization: Option<String>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct LyricsSourceDto {
    pub provider_key: String,
    pub provider_name: String,
    pub sync_kind: String,
    pub language: Option<String>,
    pub songwriters: Vec<String>,
    pub lines: Vec<LyricLineDto>,
    pub unison_song_url: Option<String>,
    pub unison_submitter: Option<String>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct LyricsTranslationDto {
    pub romanized: Vec<Option<String>>,
    pub translated: Vec<Option<String>>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct SkipSegmentDto {
    pub start_secs: f64,
    pub end_secs: f64,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct DownloadedTrackDto {
    pub track: TrackDto,
    pub file_path: String,
    pub duration_ms: u64,
    pub is_opus: bool,
    pub downloaded_at: u64,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub enum ResolvedLinkDto {
    Song { id: String, list: Option<String> },
    Album { id: String },
    Playlist { id: String },
    Artist { id: String },
}

// ----------------------------------------------------------------- Conversions

fn to_thumb(t: Thumb) -> ThumbDto {
    ThumbDto {
        url: t.url,
        width: t.width,
        height: t.height,
    }
}

fn to_link(l: Link) -> LinkDto {
    LinkDto { name: l.name, id: l.id }
}

fn from_link(l: LinkDto) -> Link {
    Link { name: l.name, id: l.id }
}

fn from_thumb(t: ThumbDto) -> Thumb {
    Thumb {
        url: t.url,
        width: t.width,
        height: t.height,
    }
}

fn to_track(t: Track) -> TrackDto {
    TrackDto {
        id: t.id,
        title: t.title,
        artists: t.artists.into_iter().map(to_link).collect(),
        album: t.album.map(to_link),
        duration_secs: t.duration,
        thumbs: t.thumbs.into_iter().map(to_thumb).collect(),
        track_nr: t.track_nr,
        plays: t.plays,
        music_video: t.music_video,
        video: t.video,
        explicit: t.explicit,
        stands_for: t.stands_for,
    }
}

fn from_track(t: TrackDto) -> Track {
    Track {
        id: t.id,
        title: t.title,
        artists: t.artists.into_iter().map(from_link).collect(),
        album: t.album.map(from_link),
        duration: t.duration_secs,
        thumbs: t.thumbs.into_iter().map(from_thumb).collect(),
        track_nr: t.track_nr,
        plays: t.plays,
        music_video: t.music_video,
        video: t.video,
        explicit: t.explicit,
        stands_for: t.stands_for,
    }
}

fn to_target(t: Target) -> TargetDto {
    match t {
        Target::Song(track) => TargetDto::Song { track: to_track(track) },
        Target::Album(id) => TargetDto::Album { id },
        Target::Playlist(id) => TargetDto::Playlist { id },
        Target::Artist(id) => TargetDto::Artist { id },
    }
}

fn to_card(c: Card) -> CardDto {
    CardDto {
        title: c.title,
        subtitle: c.subtitle,
        thumbs: c.thumbs.into_iter().map(to_thumb).collect(),
        target: to_target(c.target),
        round: c.round,
        links: c.links.into_iter().map(to_link).collect(),
    }
}

fn to_shelf(s: Shelf) -> ShelfDto {
    match s.kind {
        ShelfKind::Cards(cards) => ShelfDto {
            title: s.title,
            strapline: s.strapline,
            strap_thumb: s.strap_thumb,
            own: s.own,
            is_songs: false,
            song_rows: 0,
            cards: cards.into_iter().map(to_card).collect(),
            tracks: Vec::new(),
        },
        ShelfKind::Songs { tracks, rows, .. } => ShelfDto {
            title: s.title,
            strapline: s.strapline,
            strap_thumb: s.strap_thumb,
            own: s.own,
            is_songs: true,
            song_rows: rows,
            cards: Vec::new(),
            tracks: tracks.into_iter().map(to_track).collect(),
        },
    }
}

fn to_chip(c: Chip) -> ChipDto {
    ChipDto {
        title: c.title,
        params: c.params,
        selected: c.selected,
    }
}

fn to_collection(c: Collection) -> CollectionDto {
    CollectionDto {
        id: c.id,
        is_album: c.is_album,
        save_id: c.save_id,
        title: c.title,
        subtitle: c.subtitle,
        artists: c.artists.into_iter().map(to_link).collect(),
        description: c.description,
        thumbs: c.thumbs.into_iter().map(to_thumb).collect(),
        tracks: c.tracks.into_iter().map(to_track).collect(),
        count: c.count,
        owned: c.owned,
    }
}

fn to_artist(a: ArtistPage) -> ArtistPageDto {
    ArtistPageDto {
        id: a.id,
        name: a.name,
        banner: a.banner.into_iter().map(to_thumb).collect(),
        subscribers: a.subscribers,
        subscribed: a.subscribed,
        channel_id: a.channel_id,
        description: a.description,
        top_songs: a.top.into_iter().map(to_track).collect(),
        top_playlist: a.top_playlist,
        albums: a.releases.into_iter().flat_map(|s| s.cards).map(to_card).collect(),
        videos: a.videos.into_iter().map(to_card).collect(),
        library: a.library.into_iter().map(to_card).collect(),
        playlists: a.playlists.into_iter().map(to_card).collect(),
        similar: a.similar.into_iter().map(to_card).collect(),
    }
}

fn to_lyrics_sources(set: LyricsSet) -> Vec<LyricsSourceDto> {
    set.sources
        .into_iter()
        .filter(lyrics::usable)
        .map(|l| {
            let sync_kind = match l.sync {
                lyrics::Sync::Word => "word",
                lyrics::Sync::Line => "line",
                lyrics::Sync::None => "none",
            };
            let unison_song_url = l.unison.as_ref().map(|u| u.song_url());
            let unison_submitter = l.unison.as_ref().and_then(|u| u.submitter.as_ref().map(|(n, _)| n.clone()));
            LyricsSourceDto {
                provider_key: l.provider.key().to_owned(),
                provider_name: l.provider.name().to_owned(),
                sync_kind: sync_kind.to_owned(),
                language: l.language,
                songwriters: l.songwriters,
                lines: l
                    .lines
                    .into_iter()
                    .map(|line| LyricLineDto {
                        start_ms: line.start,
                        duration_ms: line.dur,
                        text: line.text,
                        parts: line
                            .parts
                            .into_iter()
                            .map(|p| LyricPartDto {
                                start_ms: p.start,
                                duration_ms: p.dur,
                                text: p.text,
                                is_background: p.bg,
                            })
                            .collect(),
                        instrumental: line.instrumental,
                        romanization: line.romanization,
                    })
                    .collect(),
                unison_song_url,
                unison_submitter,
            }
        })
        .collect()
}

// --------------------------------------------------------------- Public FFI API

pub async fn init_app(data_dir: String, language: Option<String>) -> anyhow::Result<()> {
    if CORE.get().is_some() {
        return Ok(());
    }
    let dir = PathBuf::from(data_dir);
    let mobile = Arc::new(MobileCore::new(dir, language)?);
    let _ = CORE.set(mobile.clone());
    // Ensure visitor data, cookie rotation, and solver warm-up run in the background
    // without blocking startup. Google revokes sessions that never rotate cookies
    // (__Secure-1PSIDTS / SIDCC), so mirror desktop's 10-minute RotateCookies loop.
    let api = mobile.api.clone();
    let http = mobile.http.clone();
    let jsc = mobile.jsc.clone();
    rt().spawn(async move {
        let _ = api.visitor_data(false).await;
        if let Some(session) = api.account() {
            api.ensure_visitor().await;
            if let Err(e) = api.rotate().await {
                log::info!("initial cookie rotation skipped/failed: {e:#}");
            }
            if matches!(session.is_premium(&http).await, Ok(true)) {
                let _ = jsc.warm(&http, ytm_core::jsc::Script::Web).await;
            }
        }
        const ROTATE_EVERY: std::time::Duration = std::time::Duration::from_secs(10 * 60);
        loop {
            tokio::time::sleep(ROTATE_EVERY).await;
            if api.account().is_some() {
                api.ensure_visitor().await;
                if let Err(e) = api.rotate().await {
                    log::info!("periodic cookie rotation failed: {e:#}");
                }
            }
        }
    });
    Ok(())
}

pub fn is_logged_in() -> bool {
    CORE.get().is_some_and(|c| c.api.account().is_some())
}

pub async fn set_google_cookies(cookie_header: String) -> anyhow::Result<AccountInfoDto> {
    let c = core()?.clone();
    run_on_rt(async move {
        let session = c.api.session_from_cookie(&cookie_header).await?;
        anyhow::ensure!(c.api.sign_in(session.clone()), "failed to save Google session");
        let (name, avatar_url) = ytm::account(&c.api).await.unwrap_or((None, None));
        let is_premium = session.is_premium(&c.http).await.unwrap_or(false);
        if is_premium {
            let jsc = c.jsc.clone();
            let http = c.http.clone();
            tokio::spawn(async move {
                let _ = jsc.warm(&http, ytm_core::jsc::Script::Web).await;
            });
        }
        Ok(AccountInfoDto {
            name,
            avatar_url,
            is_premium,
        })
    })
    .await
}

pub async fn logout() -> anyhow::Result<()> {
    let c = core()?;
    c.api.sign_out();
    Ok(())
}

pub async fn get_account_info() -> anyhow::Result<Option<AccountInfoDto>> {
    let c = core()?.clone();
    let Some(session) = c.api.account() else {
        return Ok(None);
    };
    run_on_rt(async move {
        let (name, avatar_url) = ytm::account(&c.api).await?;
        let is_premium = session.is_premium(&c.http).await.unwrap_or(false);
        Ok(Some(AccountInfoDto {
            name,
            avatar_url,
            is_premium,
        }))
    })
    .await
}

pub async fn get_channels() -> anyhow::Result<Vec<ChannelInfoDto>> {
    let c = core()?.clone();
    let current = c.api.account().and_then(|s| s.channel().map(str::to_owned));
    run_on_rt(async move {
        let list = ytm::channels(&c.api).await?;
        Ok(list
            .into_iter()
            .map(|ch| ChannelInfoDto {
                active: ch.page_id == current,
                name: ch.name,
                handle: ch.handle,
                has_channel: ch.has_channel,
                page_id: ch.page_id,
            })
            .collect())
    })
    .await
}

pub async fn switch_channel(page_id: Option<String>) -> anyhow::Result<()> {
    let c = core()?;
    let epoch = c.api.epoch();
    c.api.switch_channel(page_id, epoch)?;
    Ok(())
}

pub async fn get_home(params: Option<String>) -> anyhow::Result<HomeFeedDto> {
    let c = core()?.clone();
    let auth = c.api.account().is_some();
    run_on_rt(async move {
        let page = ytm::home(&c.api, params.as_deref(), auth, false).await?;
        Ok(HomeFeedDto {
            chips: page.chips.into_iter().map(to_chip).collect(),
            shelves: page.shelves.into_iter().map(to_shelf).collect(),
            continuation: page.continuation,
        })
    })
    .await
}

pub async fn get_home_more(token: String) -> anyhow::Result<HomeFeedDto> {
    let c = core()?.clone();
    let auth = c.api.account().is_some();
    run_on_rt(async move {
        let page = ytm::home_more(&c.api, &token, auth, false).await?;
        Ok(HomeFeedDto {
            chips: page.chips.into_iter().map(to_chip).collect(),
            shelves: page.shelves.into_iter().map(to_shelf).collect(),
            continuation: page.continuation,
        })
    })
    .await
}

pub async fn get_moods() -> anyhow::Result<Vec<MoodGroupDto>> {
    let c = core()?.clone();
    let auth = c.api.account().is_some();
    run_on_rt(async move {
        let groups = ytm::moods(&c.api, auth).await?;
        Ok(groups
            .into_iter()
            .map(|g| MoodGroupDto {
                title: g.title,
                moods: g
                    .moods
                    .into_iter()
                    .map(|m| MoodDto {
                        title: m.title,
                        params: m.params,
                        color: m.color,
                    })
                    .collect(),
            })
            .collect())
    })
    .await
}

pub async fn get_mood_page(params: String) -> anyhow::Result<MoodPageDto> {
    let c = core()?.clone();
    let auth = c.api.account().is_some();
    run_on_rt(async move {
        let page = ytm::mood(&c.api, &params, auth).await?;
        Ok(MoodPageDto {
            params: page.params,
            title: page.title,
            shelves: page.shelves.into_iter().map(to_shelf).collect(),
        })
    })
    .await
}

pub async fn get_suggestions(query: String) -> anyhow::Result<SuggestionsDto> {
    let c = core()?.clone();
    let auth = c.api.account().is_some();
    run_on_rt(async move {
        let (suggestions, hits) = ytm::suggestions(&c.api, &query, auth).await?;
        Ok(SuggestionsDto {
            suggestions: suggestions
                .into_iter()
                .map(|s| SuggestionDto {
                    text: s.text,
                    forget_token: s.forget,
                })
                .collect(),
            hits: hits.into_iter().map(to_card).collect(),
        })
    })
    .await
}

pub async fn forget_search(token: String) -> anyhow::Result<()> {
    let c = core()?.clone();
    run_on_rt(async move { ytm::forget_search(&c.api, &token).await }).await
}

pub async fn search(query: String, filter: SearchFilterDto) -> anyhow::Result<SearchResultDto> {
    let c = core()?.clone();
    let auth = c.api.account().is_some();
    run_on_rt(async move {
        match filter {
            SearchFilterDto::Songs => {
                let p = ytm::search_songs_page(&c.api, &query, auth).await?;
                Ok(SearchResultDto {
                    tracks: p.tracks.into_iter().map(to_track).collect(),
                    cards: Vec::new(),
                    continuation: p.continuation,
                })
            }
            SearchFilterDto::Videos => {
                let p = ytm::search_videos_page(&c.api, &query, auth).await?;
                Ok(SearchResultDto {
                    tracks: p.tracks.into_iter().map(to_track).collect(),
                    cards: Vec::new(),
                    continuation: p.continuation,
                })
            }
            SearchFilterDto::Episodes => {
                let tracks = ytm::search_episodes(&c.api, &query, auth).await?;
                Ok(SearchResultDto {
                    tracks: tracks.into_iter().map(to_track).collect(),
                    cards: Vec::new(),
                    continuation: None,
                })
            }
            other => {
                let ytm_filter = match other {
                    SearchFilterDto::Albums => ytm::Filter::Albums,
                    SearchFilterDto::Artists => ytm::Filter::Artists,
                    SearchFilterDto::Playlists => ytm::Filter::Playlists,
                    SearchFilterDto::Community => ytm::Filter::Community,
                    SearchFilterDto::Podcasts => ytm::Filter::Podcasts,
                    SearchFilterDto::Songs | SearchFilterDto::Videos | SearchFilterDto::Episodes => unreachable!(),
                };
                let cards = ytm::search_cards(&c.api, &query, ytm_filter, auth).await?;
                Ok(SearchResultDto {
                    tracks: Vec::new(),
                    cards: cards.into_iter().map(to_card).collect(),
                    continuation: None,
                })
            }
        }
    })
    .await
}

pub async fn search_more(token: String) -> anyhow::Result<SearchResultDto> {
    let c = core()?.clone();
    let auth = c.api.account().is_some();
    run_on_rt(async move {
        let p = ytm::search_more(&c.api, &token, auth).await?;
        Ok(SearchResultDto {
            tracks: p.tracks.into_iter().map(to_track).collect(),
            cards: Vec::new(),
            continuation: p.continuation,
        })
    })
    .await
}

pub async fn search_in_library(query: String, uploads_only: bool) -> anyhow::Result<SearchResultDto> {
    let c = core()?.clone();
    let scope = if uploads_only { ytm::Scope::Uploads } else { ytm::Scope::Library };
    run_on_rt(async move {
        let res = ytm::search_in(&c.api, &query, scope).await?;
        let mut tracks: Vec<TrackDto> = res.tracks.into_iter().map(to_track).collect();
        tracks.extend(res.episodes.into_iter().map(to_track));
        Ok(SearchResultDto {
            tracks,
            cards: res.cards.into_iter().map(to_card).collect(),
            continuation: None,
        })
    })
    .await
}

pub async fn get_album(id: String) -> anyhow::Result<CollectionDto> {
    let c = core()?.clone();
    run_on_rt(async move { Ok(to_collection(ytm::album(&c.api, &id).await?)) }).await
}

pub async fn get_playlist(id: String) -> anyhow::Result<CollectionDto> {
    let c = core()?.clone();
    let auth = c.api.account().is_some();
    run_on_rt(async move { Ok(to_collection(ytm::playlist(&c.api, &id, auth, None).await?)) }).await
}

pub async fn get_artist(id: String) -> anyhow::Result<ArtistPageDto> {
    let c = core()?.clone();
    let auth = c.api.account().is_some();
    run_on_rt(async move { Ok(to_artist(ytm::artist(&c.api, &id, auth).await?)) }).await
}

pub async fn resolve_link(text_or_url: String) -> anyhow::Result<Option<ResolvedLinkDto>> {
    let c = core()?.clone();
    let Some(parsed) = ytm_core::link::parse(&text_or_url) else {
        return Ok(None);
    };
    match parsed {
        ytm_core::link::Link::Song { id, list, .. } => Ok(Some(ResolvedLinkDto::Song { id, list })),
        ytm_core::link::Link::Page(Target::Album(id)) => Ok(Some(ResolvedLinkDto::Album { id })),
        ytm_core::link::Link::Page(Target::Playlist(id)) => Ok(Some(ResolvedLinkDto::Playlist { id })),
        ytm_core::link::Link::Page(Target::Artist(id)) => Ok(Some(ResolvedLinkDto::Artist { id })),
        ytm_core::link::Link::Page(Target::Song(t)) => Ok(Some(ResolvedLinkDto::Song {
            id: t.id,
            list: None,
        })),
        ytm_core::link::Link::Resolve(url) => {
            run_on_rt(async move {
                let Some(target) = ytm::resolve(&c.api, &url).await? else {
                    return Ok(None);
                };
                Ok(Some(match target {
                    Target::Song(t) => ResolvedLinkDto::Song {
                        id: t.id,
                        list: None,
                    },
                    Target::Album(id) => ResolvedLinkDto::Album { id },
                    Target::Playlist(id) => ResolvedLinkDto::Playlist { id },
                    Target::Artist(id) => ResolvedLinkDto::Artist { id },
                }))
            })
            .await
        }
        ytm_core::link::Link::Jam(_)
        | ytm_core::link::Link::SongArtist { .. }
        | ytm_core::link::Link::Theme(_)
        | ytm_core::link::Link::Elsewhere(_)
        | ytm_core::link::Link::SpotifyPlaylist(_) => Ok(None),
    }
}

pub async fn get_library() -> anyhow::Result<LibraryDto> {
    let c = core()?.clone();
    run_on_rt(async move {
        let (playlists, albums, podcasts, artists) = tokio::join!(
            ytm::saved_playlists(&c.api),
            ytm::saved_albums(&c.api),
            ytm::saved_podcasts(&c.api),
            ytm::subscribed_artists(&c.api),
        );
        Ok(LibraryDto {
            playlists: playlists.unwrap_or_default().into_iter().map(to_card).collect(),
            albums: albums.unwrap_or_default().into_iter().map(to_card).collect(),
            podcasts: podcasts.unwrap_or_default().into_iter().map(to_card).collect(),
            artists: artists.unwrap_or_default().into_iter().map(to_card).collect(),
        })
    })
    .await
}

pub async fn get_history() -> anyhow::Result<Vec<TrackDto>> {
    let c = core()?.clone();
    run_on_rt(async move { Ok(ytm::history(&c.api).await?.into_iter().map(to_track).collect()) }).await
}

pub async fn get_uploads() -> anyhow::Result<Vec<TrackDto>> {
    let c = core()?.clone();
    run_on_rt(async move { Ok(ytm::uploads(&c.api).await?.into_iter().map(to_track).collect()) }).await
}

pub async fn resolve_stream_url(video_id: String, prefer_opus: bool) -> anyhow::Result<StreamUrlDto> {
    let c = core()?.clone();
    if let Some(local) = get_downloaded_track_path(video_id.clone())
        && let Some(entry) = c.downloads.lock().unwrap().get(&video_id).cloned()
    {
        return Ok(StreamUrlDto {
            url: String::new(),
            user_agent: String::new(),
            duration_ms: entry.duration_ms,
            loudness_db: None,
            is_opus: entry.is_opus,
            is_hls: false,
            local_path: Some(local),
        });
    }
    run_on_rt(async move {
        let resolved = playback::resolve_audio_stream(&c.api, &c.http, &c.jsc, &video_id, prefer_opus).await?;
        Ok(StreamUrlDto {
            url: resolved.url,
            user_agent: resolved.user_agent,
            duration_ms: resolved.duration_ms,
            loudness_db: resolved.loudness_db,
            is_opus: resolved.is_opus,
            is_hls: resolved.is_hls,
            local_path: None,
        })
    })
    .await
}

pub async fn get_radio_queue(video_id: String) -> anyhow::Result<Vec<TrackDto>> {
    let c = core()?.clone();
    let auth = c.api.account().is_some();
    run_on_rt(async move {
        let tracks = ytm::radio(&c.api, &video_id, None, auth, 25).await?;
        Ok(tracks.into_iter().map(to_track).collect())
    })
    .await
}

pub async fn get_lyrics(track: TrackDto) -> anyhow::Result<Vec<LyricsSourceDto>> {
    let c = core()?.clone();
    let track = from_track(track);
    run_on_rt(async move {
        let (bare_song, main_artist) = ytm::lyrics_names(&track);
        let artist_line = track.artist_line();
        let album_name = track.album.as_ref().map(|a| a.name.clone());
        let q = lyrics::Query {
            video_id: &track.id,
            song: &track.title,
            artist: &artist_line,
            album: album_name.as_deref(),
            duration: track.duration,
            bare_song: &bare_song,
            main_artist: &main_artist,
        };
        let set = c.lyrics.fetch(&q, ytm::lyrics(&c.api, &track.id)).await?;
        Ok(to_lyrics_sources(set))
    })
    .await
}

pub async fn translate_lyrics(
    cache_key: String,
    lines: Vec<String>,
    lang: Option<String>,
    target_lang: String,
) -> anyhow::Result<LyricsTranslationDto> {
    let c = core()?.clone();
    run_on_rt(async move {
        let extras = c
            .translate
            .extras(&cache_key, &lines, lang.as_deref(), &target_lang, true)
            .await
            .unwrap_or_default();
        Ok(LyricsTranslationDto {
            romanized: extras.roman,
            translated: extras.trans,
        })
    })
    .await
}

pub async fn get_sponsorblock_segments(video_id: String) -> anyhow::Result<Vec<SkipSegmentDto>> {
    let c = core()?.clone();
    run_on_rt(async move {
        let segs = sponsorblock::segments(&c.http, &video_id).await?;
        Ok(segs
            .into_iter()
            .map(|s| SkipSegmentDto {
                start_secs: s.start,
                end_secs: s.end,
            })
            .collect())
    })
    .await
}

pub async fn get_song_rating(video_id: String) -> anyhow::Result<Option<String>> {
    let c = core()?.clone();
    if c.api.account().is_none() {
        return Ok(None);
    }
    run_on_rt(async move {
        let rating = ytm::song_rating(&c.api, &video_id).await?;
        Ok(rating.and_then(|r| match r {
            ytm::SongRating::Like => Some("like".to_owned()),
            ytm::SongRating::Dislike => Some("dislike".to_owned()),
            ytm::SongRating::Indifferent => None,
        }))
    })
    .await
}

pub async fn set_song_like(video_id: String, like: bool) -> anyhow::Result<()> {
    let c = core()?.clone();
    run_on_rt(async move { ytm::set_like(&c.api, &video_id, like).await }).await
}

pub async fn dislike_song(video_id: String) -> anyhow::Result<()> {
    let c = core()?.clone();
    run_on_rt(async move { ytm::dislike(&c.api, &video_id).await }).await
}

pub async fn save_collection(playlist_id: String, save: bool) -> anyhow::Result<()> {
    let c = core()?.clone();
    run_on_rt(async move { ytm::save_collection(&c.api, &playlist_id, save).await }).await
}

pub async fn set_artist_subscribed(channel_id: String, subscribed: bool) -> anyhow::Result<()> {
    let c = core()?.clone();
    run_on_rt(async move { ytm::set_subscribed(&c.api, &channel_id, subscribed).await }).await
}

pub async fn create_playlist(title: String, video_id: Option<String>) -> anyhow::Result<String> {
    let c = core()?.clone();
    run_on_rt(async move { ytm::create_playlist(&c.api, &title, video_id.as_deref()).await }).await
}

pub async fn add_to_playlist(playlist_id: String, video_ids: Vec<String>) -> anyhow::Result<()> {
    let c = core()?.clone();
    run_on_rt(async move {
        ytm::add_videos(&c.api, &playlist_id, &video_ids, ytm::Duplicates::Skip).await?;
        Ok(())
    })
    .await
}

pub async fn report_playback(video_id: String) -> anyhow::Result<()> {
    let c = core()?.clone();
    if c.api.account().is_none() {
        return Ok(());
    }
    run_on_rt(async move {
        let sts = c.jsc.player(&c.http, ytm_core::jsc::Script::Web).await.ok().map(|p| p.sts);
        let _ = ytm::report_play(&c.api, &video_id, sts).await?;
        Ok(())
    })
    .await
}

pub async fn download_track(track: TrackDto, prefer_opus: bool) -> anyhow::Result<DownloadedTrackDto> {
    let c = core()?.clone();
    run_on_rt(async move {
        let resolved = playback::resolve_download_stream(&c.api, &c.http, &c.jsc, &track.id, prefer_opus).await?;
        let ext = if resolved.is_opus { "webm" } else { "m4a" };
        let dest = c.data_dir.join("downloads").join(format!("{}.{}", sanitize_id(&track.id), ext));
        let tmp = dest.with_extension(format!("{ext}.part"));

        let bytes = playback::download_audio_bytes(&c.http, &resolved).await?;
        std::fs::write(&tmp, &bytes)?;
        std::fs::rename(&tmp, &dest)?;

        let entry = DownloadedEntry {
            track: track.clone(),
            file_path: dest.to_string_lossy().into_owned(),
            duration_ms: resolved.duration_ms,
            is_opus: resolved.is_opus,
            downloaded_at: ytm_core::unix_secs(),
        };
        {
            let mut guard = c.downloads.lock().unwrap();
            guard.insert(track.id.clone(), entry.clone());
            c.save_downloads(&guard)?;
        }
        Ok(DownloadedTrackDto {
            track: entry.track,
            file_path: entry.file_path,
            duration_ms: entry.duration_ms,
            is_opus: entry.is_opus,
            downloaded_at: entry.downloaded_at,
        })
    })
    .await
}

pub fn get_downloaded_tracks() -> anyhow::Result<Vec<DownloadedTrackDto>> {
    let c = core()?;
    let guard = c.downloads.lock().unwrap();
    let mut items: Vec<DownloadedTrackDto> = guard
        .values()
        .filter(|e| is_valid_downloaded_file(Path::new(&e.file_path)))
        .map(|e| DownloadedTrackDto {
            track: e.track.clone(),
            file_path: e.file_path.clone(),
            duration_ms: e.duration_ms,
            is_opus: e.is_opus,
            downloaded_at: e.downloaded_at,
        })
        .collect();
    items.sort_by_key(|a| std::cmp::Reverse(a.downloaded_at));
    Ok(items)
}

pub fn get_downloaded_track_path(video_id: String) -> Option<String> {
    let c = CORE.get()?;
    let guard = c.downloads.lock().unwrap();
    guard
        .get(&video_id)
        .filter(|e| is_valid_downloaded_file(Path::new(&e.file_path)))
        .map(|e| e.file_path.clone())
}

pub fn delete_downloaded_track(video_id: String) -> anyhow::Result<()> {
    let c = core()?;
    let mut guard = c.downloads.lock().unwrap();
    if let Some(entry) = guard.remove(&video_id) {
        let _ = std::fs::remove_file(&entry.file_path);
        c.save_downloads(&guard)?;
    }
    Ok(())
}

pub fn get_cache_size_bytes() -> u64 {
    CORE.get().map_or(0, |c| cache::size(&c.data_dir))
}

pub fn clear_cache() -> u64 {
    CORE.get().map_or(0, |c| cache::clear(&c.data_dir, false))
}

pub fn set_content_locale(hl: String, gl: String) -> anyhow::Result<()> {
    let c = core()?;
    c.api.set_locale(locale::Locale::from_codes(Some(&hl), Some(&gl)));
    Ok(())
}

pub fn set_restricted_mode(enabled: bool) {
    if let Some(c) = CORE.get() {
        c.api.set_restricted(enabled);
    }
}

pub fn pick_best_thumbnail(thumbs: Vec<ThumbDto>, min_px: u32) -> Option<String> {
    let converted: Vec<Thumb> = thumbs.into_iter().map(from_thumb).collect();
    model::pick(&converted, min_px).map(|u| model::sized(u, min_px))
}

fn is_valid_downloaded_file(path: &Path) -> bool {
    use std::io::Read;
    let Ok(meta) = std::fs::metadata(path) else {
        return false;
    };
    if meta.len() < 1024 {
        return false;
    }
    let Ok(mut f) = std::fs::File::open(path) else {
        return false;
    };
    let mut head = [0u8; 16];
    let Ok(n) = f.read(&mut head) else {
        return false;
    };
    let slice = &head[..n];
    !slice.starts_with(b"#EXTM3U")
        && !slice.starts_with(b"<!DOCTYPE")
        && !slice.starts_with(b"<html")
        && !slice.starts_with(b"<HTML")
}

fn sanitize_id(id: &str) -> String {
    id.chars()
        .map(|c| if c.is_ascii_alphanumeric() || c == '-' || c == '_' { c } else { '_' })
        .collect()
}

// Keep unused Provider import warning-free if needed by future source filtering.
#[allow(dead_code)]
fn _provider_unused(_: Provider) {}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn sanitize_id_replaces_unsafe_chars() {
        assert_eq!(sanitize_id("dQw4w9WgXcQ"), "dQw4w9WgXcQ");
        assert_eq!(sanitize_id("a/b:c?d"), "a_b_c_d");
    }

    #[test]
    fn corrupt_m3u8_saved_as_m4a_is_rejected() {
        let dir = std::env::temp_dir().join(format!("ytm-dl-check-{}", std::process::id()));
        let _ = std::fs::create_dir_all(&dir);
        let bad = dir.join("bad.m4a");
        let mut m3u8 = b"#EXTM3U\n#EXT-X-VERSION:3\n".to_vec();
        m3u8.resize(2048, b'a');
        std::fs::write(&bad, &m3u8).unwrap();
        assert!(!is_valid_downloaded_file(&bad));
        assert!(!playback::is_valid_audio_bytes(&m3u8));

        let good = dir.join("good.m4a");
        let mut mp4 = vec![0u8; 2048];
        mp4[4..8].copy_from_slice(b"ftyp");
        std::fs::write(&good, &mp4).unwrap();
        assert!(is_valid_downloaded_file(&good));
        assert!(playback::is_valid_audio_bytes(&mp4));
        let _ = std::fs::remove_dir_all(&dir);
    }

    #[test]
    fn pick_best_thumbnail_prefers_smallest_above_min_or_largest() {
        let thumbs = vec![
            ThumbDto {
                url: "https://lh3.googleusercontent.com/abc=w60-h60-l90-rj".into(),
                width: 60,
                height: 60,
            },
            ThumbDto {
                url: "https://lh3.googleusercontent.com/abc=w300-h300-l90-rj".into(),
                width: 300,
                height: 300,
            },
            ThumbDto {
                url: "https://lh3.googleusercontent.com/abc=w720-h720-l90-rj".into(),
                width: 720,
                height: 720,
            },
        ];
        assert_eq!(
            pick_best_thumbnail(thumbs.clone(), 250).as_deref(),
            Some("https://lh3.googleusercontent.com/abc=w250-h250-l90-rj")
        );
        assert_eq!(
            pick_best_thumbnail(thumbs, 1000).as_deref(),
            Some("https://lh3.googleusercontent.com/abc=w1000-h1000-l90-rj")
        );
    }

    #[tokio::test]
    async fn init_and_local_helpers_work_without_network() {
        let dir = std::env::temp_dir().join(format!("ytm-bridge-test-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        init_app(dir.to_string_lossy().into_owned(), Some("en-US".into()))
            .await
            .unwrap();
        assert!(!is_logged_in());
        set_content_locale("en".into(), "US".into()).unwrap();
        set_restricted_mode(false);
        assert_eq!(get_downloaded_tracks().unwrap().len(), 0);
        assert_eq!(get_downloaded_track_path("missing".into()), None);
        assert_eq!(get_cache_size_bytes(), 0);
        assert_eq!(clear_cache(), 0);

        let song = resolve_link("https://youtu.be/lYBUbBu4W08".into())
            .await
            .unwrap();
        assert!(matches!(
            song,
            Some(ResolvedLinkDto::Song { ref id, list: None }) if id == "lYBUbBu4W08"
        ));
        let _ = std::fs::remove_dir_all(&dir);
    }
}

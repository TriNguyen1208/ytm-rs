//! Shared audio stream URL resolution for mobile (`just_audio` / ExoPlayer / AVPlayer)
//! and podcast feed probing.

use std::sync::Arc;
use std::time::Duration;

use crate::innertube::{self, Want};
use crate::jsc::Solver;
use crate::webmusic;
use crate::ytmapi::Api;

const FEED_STALL: Duration = Duration::from_secs(10);

/// Resolved stream ready for a native player (Android ExoPlayer / iOS AVPlayer) or download.
#[derive(Clone, Debug)]
pub struct ResolvedAudio {
    pub url: String,
    pub user_agent: String,
    pub size: u64,
    pub duration_ms: u64,
    pub loudness_db: Option<f32>,
    pub is_opus: bool,
    pub is_hls: bool,
}

/// Where a podcast feed's file ends up after its redirects (trackers, mostly), and its
/// size: asked with a one-byte range, which also shows the server serves ranges.
pub async fn probe_feed(http: &reqwest::Client, url: &str, ua: &str) -> anyhow::Result<(String, u64)> {
    let resp = tokio::time::timeout(
        FEED_STALL,
        http.get(url).header("User-Agent", ua).header("Range", "bytes=0-0").send(),
    )
    .await
    .map_err(|_| anyhow::anyhow!("the podcast's server didn't answer"))?
    .and_then(reqwest::Response::error_for_status)
    .map_err(reqwest::Error::without_url)?;
    anyhow::ensure!(
        resp.status() == reqwest::StatusCode::PARTIAL_CONTENT,
        "the podcast's server doesn't serve ranges ({})",
        resp.status()
    );
    let total = resp
        .headers()
        .get(reqwest::header::CONTENT_RANGE)
        .and_then(|v| v.to_str().ok())
        .and_then(|v| v.rsplit_once('/'))
        .and_then(|(_, t)| t.parse().ok())
        .ok_or_else(|| anyhow::anyhow!("the podcast's server didn't give the file's size"))?;
    Ok((resp.url().to_string(), total))
}

/// Resolve the best playable audio URL for streaming `video_id`.
///
/// `prefer_opus` should be `true` on Android (ExoPlayer handles WebM/Opus 251) and
/// `false` on iOS (`AVPlayer` plays HLS AAC and MP4/AAC natively, not WebM/Opus).
pub async fn resolve_audio_stream(
    api: &Api,
    http: &reqwest::Client,
    jsc: &Arc<Solver>,
    video_id: &str,
    prefer_opus: bool,
) -> anyhow::Result<ResolvedAudio> {
    resolve_audio_inner(api, http, jsc, video_id, prefer_opus, !prefer_opus).await
}

/// Resolve a direct binary audio file URL for offline download (never an `.m3u8` HLS playlist).
pub async fn resolve_download_stream(
    api: &Api,
    http: &reqwest::Client,
    jsc: &Arc<Solver>,
    video_id: &str,
    prefer_opus: bool,
) -> anyhow::Result<ResolvedAudio> {
    resolve_audio_inner(api, http, jsc, video_id, prefer_opus, false).await
}

async fn resolve_audio_inner(
    api: &Api,
    http: &reqwest::Client,
    jsc: &Arc<Solver>,
    video_id: &str,
    prefer_opus: bool,
    prefer_hls: bool,
) -> anyhow::Result<ResolvedAudio> {
    let want = if prefer_opus { Want::Play } else { Want::Aac };
    let session = api.account();

    // 1. Primary path: visionOS (on iOS streaming prefers audio-only HLS playlist for instant
    //    start and immunity to 1 MiB progressive throttling; for downloads or when HLS is
    //    unavailable, uses progressive AAC/Opus from the same /player response).
    let vd = api.visitor_data(false).await?;
    let primary = innertube::visionos_hls_or_audio(http, video_id, &vd, prefer_hls, want).await;
    if let Ok((s, is_hls)) = primary {
        return Ok(ResolvedAudio {
            url: s.url,
            user_agent: innertube::UA.to_owned(),
            size: s.size,
            duration_ms: s.duration_ms,
            loudness_db: s.loudness_db,
            is_opus: s.opus,
            is_hls,
        });
    }

    let primary_err = primary.err().unwrap();
    let account_err = is_account_error(&primary_err);

    // 2. Fast non-account fallbacks before invoking the heavier QuickJS web_music solver:
    //    iOS Producer handles Made-for-Kids tracks in a single fast request; then retry
    //    visionOS once with a refreshed visitor_data.
    if !account_err {
        if let Ok(s) = innertube::ios_producer_audio_stream(http, video_id, &vd).await {
            return Ok(ResolvedAudio {
                url: s.url,
                user_agent: innertube::IOS_PRODUCER_UA.to_owned(),
                size: s.size,
                duration_ms: s.duration_ms,
                loudness_db: s.loudness_db,
                is_opus: s.opus,
                is_hls: false,
            });
        }
        if let Ok(fresh_vd) = api.visitor_data(true).await
            && let Ok((s, is_hls)) = innertube::visionos_hls_or_audio(http, video_id, &fresh_vd, prefer_hls, want).await
        {
            return Ok(ResolvedAudio {
                url: s.url,
                user_agent: innertube::UA.to_owned(),
                size: s.size,
                duration_ms: s.duration_ms,
                loudness_db: s.loudness_db,
                is_opus: s.opus,
                is_hls,
            });
        }
    }

    // 3. Signed-in fallback: Premium web_music (also handles RSS podcast feeds in one call)
    //    or RSS feed lookup for non-Premium accounts.
    if let Some(session) = session.as_ref() {
        if matches!(session.is_premium(http).await, Ok(true)) {
            if let Ok(audio) = session.audio_stream(http, jsc, video_id, want).await {
                return match audio {
                    webmusic::Audio::YouTube(s) => Ok(ResolvedAudio {
                        url: s.url,
                        user_agent: webmusic::UA.to_owned(),
                        size: s.size,
                        duration_ms: s.duration_ms,
                        loudness_db: s.loudness_db,
                        is_opus: s.opus,
                        is_hls: false,
                    }),
                    webmusic::Audio::Feed(feed) => {
                        let (url, size) = probe_feed(http, &feed.url, webmusic::UA).await?;
                        Ok(ResolvedAudio {
                            url,
                            user_agent: webmusic::UA.to_owned(),
                            size,
                            duration_ms: feed.duration_ms,
                            loudness_db: None,
                            is_opus: false,
                            is_hls: false,
                        })
                    }
                };
            }
        } else if let Ok(Some(feed)) = session.feed(http, jsc, video_id).await {
            let (url, size) = probe_feed(http, &feed.url, webmusic::UA).await?;
            return Ok(ResolvedAudio {
                url,
                user_agent: webmusic::UA.to_owned(),
                size,
                duration_ms: feed.duration_ms,
                loudness_db: None,
                is_opus: false,
                is_hls: false,
            });
        }
    }

    Err(primary_err)
}

/// Download a resolved progressive audio stream in ranged chunks so googlevideo does not
/// throttle single-connection downloads, and verify the resulting bytes are real binary
/// audio rather than an `.m3u8` text manifest or HTML error page.
pub async fn download_audio_bytes(http: &reqwest::Client, resolved: &ResolvedAudio) -> anyhow::Result<Vec<u8>> {
    anyhow::ensure!(!resolved.is_hls, "cannot save an HLS playlist URL as a raw audio file");

    let mut out = if resolved.size > 0 {
        const CHUNK: u64 = 512 * 1024;
        let total = resolved.size;
        let is_googlevideo = resolved.url.contains("googlevideo.com");
        let mut buf = Vec::with_capacity(total.min(64 * 1024 * 1024) as usize);
        let mut start = 0u64;
        while start < total {
            let end = (start + CHUNK - 1).min(total - 1);
            let mut last_err = None;
            let mut chunk_bytes = None;
            for attempt in 0..3 {
                let req = if is_googlevideo {
                    let sep = if resolved.url.contains('?') { '&' } else { '?' };
                    http.get(format!("{}{sep}range={start}-{end}", resolved.url))
                        .header("User-Agent", &resolved.user_agent)
                } else {
                    http.get(&resolved.url)
                        .header("User-Agent", &resolved.user_agent)
                        .header("Range", format!("bytes={start}-{end}"))
                };
                match req.timeout(Duration::from_secs(20)).send().await.and_then(reqwest::Response::error_for_status) {
                    Ok(resp) => match resp.bytes().await {
                        Ok(b) if !b.is_empty() => {
                            chunk_bytes = Some(b);
                            break;
                        }
                        Ok(_) => last_err = Some(anyhow::anyhow!("empty chunk for bytes {start}-{end}")),
                        Err(e) => last_err = Some(e.into()),
                    },
                    Err(e) => last_err = Some(e.into()),
                }
                if attempt < 2 {
                    tokio::time::sleep(Duration::from_millis(300 * (attempt + 1))).await;
                }
            }
            let b = chunk_bytes.ok_or_else(|| last_err.unwrap_or_else(|| anyhow::anyhow!("download failed at byte {start}")))?;
            buf.extend_from_slice(&b);
            start += b.len() as u64;
        }
        buf
    } else {
        http.get(&resolved.url)
            .header("User-Agent", &resolved.user_agent)
            .timeout(Duration::from_secs(60))
            .send()
            .await?
            .error_for_status()?
            .bytes()
            .await?
            .to_vec()
    };

    anyhow::ensure!(is_valid_audio_bytes(&out), "downloaded data is not a valid audio file");
    if resolved.size > 0 && (out.len() as u64) > resolved.size {
        out.truncate(resolved.size as usize);
    }
    Ok(out)
}

/// Quick magic-byte check to reject `.m3u8` playlists or HTML error pages masquerading as audio.
pub fn is_valid_audio_bytes(bytes: &[u8]) -> bool {
    if bytes.len() < 128 {
        return false;
    }
    let head = bytes.get(..16).unwrap_or(bytes);
    !(head.starts_with(b"#EXTM3U")
        || head.starts_with(b"<!DOCTYPE")
        || head.starts_with(b"<html")
        || head.starts_with(b"<HTML"))
}

fn is_account_error(e: &anyhow::Error) -> bool {
    let msg = format!("{e:#}").to_ascii_lowercase();
    msg.contains("sign in") || msg.contains("age") || msg.contains("private") || msg.contains("members")
}

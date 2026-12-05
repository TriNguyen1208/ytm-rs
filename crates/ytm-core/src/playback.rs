//! Shared audio stream URL resolution for mobile (`just_audio` / ExoPlayer / AVPlayer)
//! and podcast feed probing.

use std::sync::Arc;
use std::time::Duration;

use crate::innertube::{self, Want};
use crate::jsc::Solver;
use crate::webmusic;
use crate::ytmapi::Api;

const FEED_STALL: Duration = Duration::from_secs(10);

/// Resolved stream ready for a native player (Android ExoPlayer / iOS AVPlayer).
#[derive(Clone, Debug)]
pub struct ResolvedAudio {
    pub url: String,
    pub user_agent: String,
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

/// Resolve the best playable audio URL for `video_id`.
///
/// `prefer_opus` should be `true` on Android (ExoPlayer handles WebM/Opus 251) and
/// `false` on iOS (`AVPlayer` plays MP4/AAC and HLS natively, not WebM/Opus).
pub async fn resolve_audio_stream(
    api: &Api,
    http: &reqwest::Client,
    jsc: &Arc<Solver>,
    video_id: &str,
    prefer_opus: bool,
) -> anyhow::Result<ResolvedAudio> {
    let want = if prefer_opus { Want::Play } else { Want::Aac };
    let session = api.account();

    // Try visionOS first (plain unciphered URLs for normal catalog tracks).
    let vd = api.visitor_data(false).await?;
    let primary = match innertube::audio_stream(http, video_id, &vd, want).await {
        Ok(s) => Ok(s),
        Err(e) if is_account_error(&e) => Err(e),
        Err(_) => {
            let vd = api.visitor_data(true).await?;
            innertube::audio_stream(http, video_id, &vd, want).await
        }
    };

    if let Ok(s) = primary {
        return Ok(ResolvedAudio {
            url: s.url,
            user_agent: innertube::UA.to_owned(),
            duration_ms: s.duration_ms,
            loudness_db: s.loudness_db,
            is_opus: s.opus,
            is_hls: false,
        });
    }

    // Signed-in paths: RSS podcast feeds, Premium web_music via QuickJS solver.
    if let Some(session) = session.as_ref() {
        if let Ok(Some(feed)) = session.feed(http, jsc, video_id).await {
            let (url, _) = probe_feed(http, &feed.url, webmusic::UA).await?;
            return Ok(ResolvedAudio {
                url,
                user_agent: webmusic::UA.to_owned(),
                duration_ms: feed.duration_ms,
                loudness_db: None,
                is_opus: false,
                is_hls: false,
            });
        }
        if matches!(session.is_premium(http).await, Ok(true))
            && let Ok(audio) = session.audio_stream(http, jsc, video_id, want).await
        {
            return match audio {
                webmusic::Audio::YouTube(s) => Ok(ResolvedAudio {
                    url: s.url,
                    user_agent: webmusic::UA.to_owned(),
                    duration_ms: s.duration_ms,
                    loudness_db: s.loudness_db,
                    is_opus: s.opus,
                    is_hls: false,
                }),
                webmusic::Audio::Feed(feed) => {
                    let (url, _) = probe_feed(http, &feed.url, webmusic::UA).await?;
                    Ok(ResolvedAudio {
                        url,
                        user_agent: webmusic::UA.to_owned(),
                        duration_ms: feed.duration_ms,
                        loudness_db: None,
                        is_opus: false,
                        is_hls: false,
                    })
                }
            };
        }
    }

    // Fallback: iOS Producer for Made-for-Kids tracks, then visionOS HLS manifest if available.
    if let Ok(s) = innertube::ios_producer_audio_stream(http, video_id, &vd).await {
        return Ok(ResolvedAudio {
            url: s.url,
            user_agent: innertube::IOS_PRODUCER_UA.to_owned(),
            duration_ms: s.duration_ms,
            loudness_db: s.loudness_db,
            is_opus: s.opus,
            is_hls: false,
        });
    }

    // Re-run primary error if all fallbacks failed.
    primary.map(|s| ResolvedAudio {
        url: s.url,
        user_agent: innertube::UA.to_owned(),
        duration_ms: s.duration_ms,
        loudness_db: s.loudness_db,
        is_opus: s.opus,
        is_hls: false,
    })
}

fn is_account_error(e: &anyhow::Error) -> bool {
    let msg = format!("{e:#}").to_ascii_lowercase();
    msg.contains("sign in") || msg.contains("age") || msg.contains("private") || msg.contains("members")
}

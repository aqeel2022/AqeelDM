//! Sniffer and detector for HLS and DASH streaming URLs

use reqwest::Client;
use std::time::Duration;
use anyhow::{Context, Result};
use tracing::debug;

#[derive(Debug, Clone, Copy, PartialEq, Eq, serde::Serialize, serde::Deserialize)]
pub enum DownloadProtocol {
    Http,
    Ftp,
    Torrent,
    Hls,
    Dash,
    Video,
}

pub struct StreamDetector {
    client: Client,
}

impl StreamDetector {
    pub fn new() -> Self {
        let client = Client::builder()
            .timeout(Duration::from_secs(5))
            .user_agent("AeroGet/1.0")
            .build()
            .unwrap_or_default();

        Self { client }
    }

    /// Detect download protocol based on URL pattern and extension
    pub fn detect_by_url(url: &str) -> DownloadProtocol {
        let trimmed = url.trim().to_lowercase();
        
        if trimmed.starts_with("magnet:?") {
            return DownloadProtocol::Torrent;
        }
        if trimmed.starts_with("ftp://") || trimmed.starts_with("sftp://") {
            return DownloadProtocol::Ftp;
        }
        if trimmed.ends_with(".torrent") {
            return DownloadProtocol::Torrent;
        }
        if trimmed.contains(".m3u8") || trimmed.contains("/m3u8") {
            return DownloadProtocol::Hls;
        }
        if trimmed.contains(".mpd") || trimmed.contains("/mpd") {
            return DownloadProtocol::Dash;
        }
        if trimmed.contains("youtube.com/") || trimmed.contains("youtu.be/") || trimmed.contains("vimeo.com/") {
            return DownloadProtocol::Video;
        }

        DownloadProtocol::Http
    }

    /// Asynchronously sniffs HTTP response headers to accurately detect protocol
    pub async fn sniff_protocol(&self, url: &str) -> Result<DownloadProtocol> {
        let initial = Self::detect_by_url(url);
        if initial != DownloadProtocol::Http {
            return Ok(initial);
        }

        debug!("Sniffing response headers for: {}", url);
        let resp = self.client.head(url)
            .send()
            .await
            .context("Failed sending sniffer HEAD request")?;

        if let Some(content_type) = resp.headers().get(reqwest::header::CONTENT_TYPE) {
            let ct_str = content_type.to_str().unwrap_or("").to_lowercase();
            
            if ct_str.contains("application/x-mpegurl") || ct_str.contains("application/vnd.apple.mpegurl") {
                return Ok(DownloadProtocol::Hls);
            }
            if ct_str.contains("application/dash+xml") {
                return Ok(DownloadProtocol::Dash);
            }
            if ct_str.contains("application/x-bittorrent") {
                return Ok(DownloadProtocol::Torrent);
            }
        }

        Ok(DownloadProtocol::Http)
    }
}

impl Default for StreamDetector {
    fn default() -> Self {
        Self::new()
    }
}

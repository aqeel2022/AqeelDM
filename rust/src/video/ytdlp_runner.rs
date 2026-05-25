//! Subprocess runner for yt-dlp to extract video metadata and download video/audio streams.

use std::path::PathBuf;
use std::process::Stdio;
use anyhow::{anyhow, Context, Result};
use serde::{Deserialize, Serialize};
use tokio::process::Command;
use tracing::{debug, info};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct YtDlpFormat {
    pub format_id: String,
    pub url: Option<String>,
    pub ext: String,
    pub resolution: Option<String>,
    pub filesize: Option<u64>,
    pub filesize_approx: Option<u64>,
    pub vcodec: Option<String>,
    pub acodec: Option<String>,
    pub format_note: Option<String>,
    pub tbr: Option<f64>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct VideoInfo {
    pub id: String,
    pub title: String,
    pub duration: Option<f64>,
    pub thumbnail: Option<String>,
    pub description: Option<String>,
    pub formats: Vec<YtDlpFormat>,
    pub original_url: String,
}

pub struct YtDlpRunner {
    ytdlp_path: PathBuf,
}

impl YtDlpRunner {
    pub fn new(ytdlp_path: PathBuf) -> Self {
        Self { ytdlp_path }
    }

    /// Extract video metadata and list of available formats by running:
    /// `yt-dlp --dump-json <url>`
    pub async fn get_video_info(&self, url: &str) -> Result<VideoInfo> {
        info!("Extracting video info via yt-dlp: {}", url);
        
        let mut child = Command::new(&self.ytdlp_path);
        #[cfg(target_os = "windows")]
        {
            use std::os::windows::process::CommandExt;
            child.creation_flags(0x08000000);
        }
        
        let output = child
            .args([
                "--dump-json",
                "--no-playlist",
                "--js-runtimes", "node",
                "--remote-components", "ejs:github",
                url
            ])
            .stdout(Stdio::piped())
            .stderr(Stdio::piped())
            .output()
            .await
            .context("Failed to execute yt-dlp process")?;

        if !output.status.success() {
            let stderr = String::from_utf8_lossy(&output.stderr);
            return Err(anyhow!("yt-dlp extraction failed: {}", stderr));
        }

        let json_str = String::from_utf8(output.stdout)
            .context("yt-dlp output is not valid UTF-8")?;

        let info: VideoInfo = serde_json::from_str(&json_str)
            .context("Failed to parse yt-dlp JSON output")?;

        Ok(info)
    }

    /// Run yt-dlp to download a specific format of the video to the specified output folder
    pub async fn download_format(&self, url: &str, format_id: &str, output_path: &str) -> Result<()> {
        info!("Downloading video stream with format {} for {}", format_id, url);

        let mut child = Command::new(&self.ytdlp_path);
        #[cfg(target_os = "windows")]
        {
            use std::os::windows::process::CommandExt;
            child.creation_flags(0x08000000);
        }

        let output = child
            .args([
                "-f", format_id,
                "-o", output_path,
                "--no-playlist",
                url
            ])
            .output()
            .await
            .context("Failed to run yt-dlp download process")?;

        if !output.status.success() {
            let stderr = String::from_utf8_lossy(&output.stderr);
            return Err(anyhow!("yt-dlp download failed: {}", stderr));
        }

        info!("yt-dlp download complete: {}", output_path);
        Ok(())
    }
}

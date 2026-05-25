//! FFmpeg muxer — merges audio and video streams

use anyhow::{Context, Result};
use std::path::PathBuf;
use tokio::process::Command;
use tracing::info;

/// FFmpeg-based audio+video muxer
pub struct FfmpegMuxer {
    ffmpeg_path: PathBuf,
}

impl FfmpegMuxer {
    pub fn new(ffmpeg_path: PathBuf) -> Self {
        Self { ffmpeg_path }
    }

    /// Merge separate video and audio files into a single MP4
    pub async fn merge(
        &self,
        video_path: &str,
        audio_path: &str,
        output_path: &str,
    ) -> Result<()> {
        info!("Merging {} + {} -> {}", video_path, audio_path, output_path);

        let mut child = Command::new(&self.ffmpeg_path);
        #[cfg(target_os = "windows")]
        {
            use std::os::windows::process::CommandExt;
            child.creation_flags(0x08000000);
        }

        let output = child
            .args([
                "-i", video_path,
                "-i", audio_path,
                "-c:v", "copy",
                "-c:a", "copy",
                "-y", // overwrite output
                output_path,
            ])
            .output()
            .await
            .context("Failed to run ffmpeg")?;

        if !output.status.success() {
            let stderr = String::from_utf8_lossy(&output.stderr);
            anyhow::bail!("FFmpeg error: {}", stderr);
        }

        info!("Merge complete: {}", output_path);
        Ok(())
    }

    /// Convert to a different format
    pub async fn convert(
        &self,
        input_path: &str,
        output_path: &str,
        format: &str,
    ) -> Result<()> {
        let mut child = Command::new(&self.ffmpeg_path);
        #[cfg(target_os = "windows")]
        {
            use std::os::windows::process::CommandExt;
            child.creation_flags(0x08000000);
        }

        let output = child
            .args(["-i", input_path, "-f", format, "-y", output_path])
            .output()
            .await
            .context("Failed to run ffmpeg convert")?;

        if !output.status.success() {
            let stderr = String::from_utf8_lossy(&output.stderr);
            anyhow::bail!("FFmpeg convert error: {}", stderr);
        }
        Ok(())
    }
}

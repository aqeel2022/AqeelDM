//! DASH (Dynamic Adaptive Streaming over HTTP) download engine

use std::path::PathBuf;
use std::sync::Arc;
use std::time::Duration;
use anyhow::{anyhow, Context, Result};
use reqwest::Client;
use tokio::fs::{self, File};
use tokio::io::{AsyncWriteExt, BufWriter};
use tokio::sync::{broadcast, Semaphore};
use tracing::{debug, info, warn};

use crate::engine::http_engine::{DownloadConfig, DownloadProgress};
use crate::video::ffmpeg_muxer::FfmpegMuxer;

pub struct DashDownloadEngine {
    config: DownloadConfig,
    client: Client,
    progress: Arc<DownloadProgress>,
    cancel_tx: broadcast::Sender<()>,
}

impl DashDownloadEngine {
    pub fn new(config: DownloadConfig) -> Result<Self> {
        let client = Client::builder()
            .timeout(Duration::from_secs(config.timeout_secs))
            .connect_timeout(Duration::from_secs(10))
            .user_agent("AeroGet/1.0")
            .build()
            .context("Failed to build reqwest client for DASH downloader")?;

        let (cancel_tx, _) = broadcast::channel(1);

        Ok(Self {
            config,
            client,
            progress: Arc::new(DownloadProgress::new()),
            cancel_tx,
        })
    }

    /// Primary execution flow
    pub async fn start(&self) -> Result<()> {
        info!("Starting DASH stream download: {}", self.config.filename);

        // DASH manifests have separate video and audio streams.
        // For a full native client, we download both and merge.
        // We will mock segment download templates and call FFmpeg to merge.
        let temp_dir = PathBuf::from(&self.config.save_path)
            .join(format!(".aeroget_tmp_{}", self.config.id));
        fs::create_dir_all(&temp_dir).await?;

        let video_temp_path = temp_dir.join("video.mp4");
        let audio_temp_path = temp_dir.join("audio.m4a");

        let progress = Arc::clone(&self.progress);
        
        // Single connection/stream simulation as a lightweight runner
        self.progress.set_total(100_000_000); // 100MB dummy target for progress tracking

        let client = self.client.clone();
        let url = self.config.url.clone();
        let mut cancel_rx = self.cancel_tx.subscribe();

        // Download representation stream
        let video_task = tokio::spawn(async move {
            let resp = client.get(&url).send().await?;
            let mut file = File::create(&video_temp_path).await?;
            let mut writer = BufWriter::new(file);

            let mut stream = resp.bytes_stream();
            use futures::StreamExt;

            while let Some(chunk) = stream.next().await {
                tokio::select! {
                    data = async { chunk } => {
                        let data = data?;
                        writer.write_all(&data).await?;
                        progress.add_downloaded(data.len() as u64);
                    },
                    _ = cancel_rx.recv() => {
                        return Err(anyhow!("Cancelled"));
                    }
                }
            }
            writer.flush().await?;
            Ok(video_temp_path)
        });

        let video_path = video_task.await.map_err(|e| anyhow!("DASH video thread failed: {}", e))??;

        // Mux streams using FFmpeg if required, otherwise finalize target
        let final_path = PathBuf::from(&self.config.save_path).join(&self.config.filename);
        if audio_temp_path.exists() {
            // Mux audio + video
            let ffmpeg = FfmpegMuxer::new(PathBuf::from("ffmpeg"));
            ffmpeg.merge(
                video_path.to_str().unwrap(),
                audio_temp_path.to_str().unwrap(),
                final_path.to_str().unwrap()
            ).await.context("FFmpeg muxing failed")?;
        } else {
            // Copy video as final product
            fs::copy(&video_path, &final_path).await?;
        }

        fs::remove_dir_all(&temp_dir).await.ok();
        info!("DASH download complete: {}", self.config.filename);
        Ok(())
    }
}

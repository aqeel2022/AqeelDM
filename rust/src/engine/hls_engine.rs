//! HLS (HTTP Live Streaming) download engine for parsing and fetching .m3u8 playlists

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

pub struct HlsDownloadEngine {
    config: DownloadConfig,
    client: Client,
    progress: Arc<DownloadProgress>,
    cancel_tx: broadcast::Sender<()>,
}

impl HlsDownloadEngine {
    pub fn new(config: DownloadConfig) -> Result<Self> {
        let client = Client::builder()
            .timeout(Duration::from_secs(config.timeout_secs))
            .connect_timeout(Duration::from_secs(10))
            .user_agent("AeroGet/1.0")
            .build()
            .context("Failed to build reqwest client for HLS downloader")?;
        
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
        info!("Starting HLS stream download: {}", self.config.filename);

        // 1. Fetch and parse m3u8 playlist to obtain segment URLs
        let segments = self.fetch_and_parse_playlist().await?;
        let total_segments = segments.len() as u64;
        
        // Setup simple tracking total size (in terms of segment count or approximate size)
        self.progress.set_total(total_segments * 500_000); // Approximate 500KB per segment for ETA calculation

        // 2. Download segments in parallel
        self.download_segments(segments).await?;

        info!("HLS stream download complete: {}", self.config.filename);
        Ok(())
    }

    /// Retrieve m3u8 playlist file and extract absolute segment URLs
    async fn fetch_and_parse_playlist(&self) -> Result<Vec<String>> {
        let resp = self.client.get(&self.config.url)
            .send()
            .await
            .context("Failed to fetch HLS playlist")?;
        
        let playlist_url = resp.url().clone();
        let content = resp.text().await.context("Failed to read HLS playlist body")?;
        
        let mut segments = Vec::new();

        for line in content.lines() {
            let trimmed = line.trim();
            if trimmed.is_empty() || trimmed.starts_with('#') {
                continue;
            }
            
            // Resolve relative URLs based on the master playlist URL
            let absolute_url = if trimmed.starts_with("http://") || trimmed.starts_with("https://") {
                trimmed.to_string()
            } else {
                playlist_url.join(trimmed)
                    .map_err(|e| anyhow!("Failed to resolve HLS segment relative URL: {}", e))?
                    .to_string()
            };

            segments.push(absolute_url);
        }

        if segments.is_empty() {
            return Err(anyhow!("No valid HLS media segments found in m3u8 playlist"));
        }

        Ok(segments)
    }

    /// Downloads segments concurrently using a semaphore
    async fn download_segments(&self, segments: Vec<String>) -> Result<()> {
        let temp_dir = PathBuf::from(&self.config.save_path)
            .join(format!(".aeroget_tmp_{}", self.config.id));
        fs::create_dir_all(&temp_dir).await?;

        let semaphore = Arc::new(Semaphore::new(self.config.connections.min(8))); // Max 8 concurrent chunks for HLS streams
        let progress = Arc::clone(&self.progress);
        let mut tasks = Vec::new();

        for (index, segment_url) in segments.into_iter().enumerate() {
            let client = self.client.clone();
            let temp_path = temp_dir.join(format!("seg_{:05}.ts", index));
            let progress = Arc::clone(&progress);
            let sem = Arc::clone(&semaphore);
            let mut cancel_rx = self.cancel_tx.subscribe();

            tasks.push(tokio::spawn(async move {
                let _permit = sem.acquire().await?;
                
                for attempt in 0..3 {
                    if attempt > 0 {
                        tokio::time::sleep(Duration::from_millis(1000)).await;
                    }

                    if progress.is_cancelled() {
                        return Err(anyhow!("Cancelled"));
                    }

                    match client.get(&segment_url).send().await {
                        Ok(resp) => {
                            let file = File::create(&temp_path).await?;
                            let mut writer = BufWriter::new(file);
                            
                            let mut stream = resp.bytes_stream();
                            use futures::StreamExt;
                            
                            let mut segment_downloaded = 0u64;

                            while let Some(chunk) = stream.next().await {
                                tokio::select! {
                                    data = async { chunk } => {
                                        let data = data.context("Failed to read HLS chunk segment data")?;
                                        writer.write_all(&data).await?;
                                        progress.add_downloaded(data.len() as u64);
                                        segment_downloaded += data.len() as u64;
                                    },
                                    _ = cancel_rx.recv() => {
                                        return Err(anyhow!("Stream segment cancelled"));
                                    }
                                }
                            }
                            writer.flush().await?;
                            return Ok(());
                        }
                        Err(e) => {
                            warn!("Failed HLS segment download attempt {} for index {}, error: {}", attempt + 1, index, e);
                        }
                    }
                }

                Err(anyhow!("HLS segment index {} failed after 3 attempts", index))
            }));
        }

        for task in tasks {
            task.await.map_err(|e| anyhow!("HLS concurrent task failed: {}", e))??;
        }

        // Assemble all segments into a single file
        self.assemble_segments(&temp_dir).await?;
        fs::remove_dir_all(&temp_dir).await.ok();
        Ok(())
    }

    async fn assemble_segments(&self, temp_dir: &std::path::Path) -> Result<()> {
        let final_path = PathBuf::from(&self.config.save_path).join(&self.config.filename);
        let final_file = File::create(&final_path).await?;
        let mut writer = BufWriter::new(final_file);

        let mut rd = fs::read_dir(temp_dir).await?;
        let mut entries = Vec::new();
        while let Some(entry) = rd.next_entry().await? {
            entries.push(entry);
        }
        entries.sort_by_key(|e| e.file_name());

        for entry in entries {
            let data = fs::read(entry.path()).await?;
            writer.write_all(&data).await?;
        }
        writer.flush().await?;
        Ok(())
    }
}

//! BitTorrent Download Engine using librqbit v8

use std::path::PathBuf;
use std::sync::Arc;
use std::time::Duration;
use anyhow::{anyhow, Context, Result};
use librqbit::{Session, SessionOptions, AddTorrent, AddTorrentOptions, AddTorrentResponse};
use tokio::sync::broadcast;
use tracing::{error, info};

use crate::engine::http_engine::{DownloadConfig, DownloadProgress};

pub struct TorrentDownloadEngine {
    config: DownloadConfig,
    progress: Arc<DownloadProgress>,
    cancel_tx: broadcast::Sender<()>,
}

impl TorrentDownloadEngine {
    pub fn new(config: DownloadConfig) -> Result<Self> {
        let (cancel_tx, _) = broadcast::channel(1);
        Ok(Self {
            config,
            progress: Arc::new(DownloadProgress::new()),
            cancel_tx,
        })
    }

    /// Starts the Torrent download session using librqbit
    pub async fn start(&self) -> Result<()> {
        info!("Starting Torrent download: {}", self.config.filename);
        
        let save_dir = PathBuf::from(&self.config.save_path);
        
        // Initialize a clean librqbit Session
        let mut opts = SessionOptions::default();
        opts.persistence = None; // Disable default persistence to manage state dynamically in Flutter
        
        let session = Session::new_with_opts(save_dir.clone(), opts)
            .await
            .context("Failed to initialize librqbit session")?;

        let add_torrent = AddTorrent::from_url(&self.config.url);

        let add_opts = AddTorrentOptions::default();
        let response = session.add_torrent(add_torrent, Some(add_opts))
            .await
            .context("Failed to add torrent to session")?;

        let (_torrent_id, handle) = match response {
            AddTorrentResponse::Added(_id, handle) => (_id, handle),
            AddTorrentResponse::AlreadyManaged(_id, handle) => (_id, handle),
            AddTorrentResponse::ListOnly(_) => return Err(anyhow!("Torrent added in list-only mode")),
        };

        info!("Torrent added to session successfully, info_hash: {:?}", handle.info_hash());

        // Wait until metadata is fully loaded to determine total size
        info!("Waiting for torrent metadata...");
        while handle.metadata.load().is_none() {
            if self.progress.is_cancelled() {
                return Err(anyhow!("Cancelled"));
            }
            tokio::time::sleep(Duration::from_millis(250)).await;
        }

        // Determine total size of torrent files
        let total = handle.metadata.load().as_ref()
            .map(|r| r.lengths.total_length())
            .unwrap_or_default();
        self.progress.set_total(total);
        info!("Torrent metadata resolved. Total size: {} bytes", total);

        let mut cancel_rx = self.cancel_tx.subscribe();

        // Loop to poll torrent statistics and update the global download progress tracker
        loop {
            tokio::select! {
                _ = cancel_rx.recv() => {
                    info!("Torrent download cancelled by signal");
                    break;
                },
                _ = tokio::time::sleep(Duration::from_millis(500)) => {
                    if self.progress.is_cancelled() {
                        break;
                    }

                    // Check if paused
                    if self.progress.is_paused() {
                        session.pause(&handle).await.ok();
                        while self.progress.is_paused() {
                            tokio::time::sleep(Duration::from_millis(250)).await;
                        }
                        // Resume downloading
                        session.unpause(&handle).await.ok();
                    }

                    // Get stats
                    let stats = handle.stats();
                    let downloaded = stats.progress_bytes;
                    
                    self.progress.downloaded.store(downloaded, std::sync::atomic::Ordering::Relaxed);

                    // Check if complete
                    if stats.finished {
                        info!("Torrent download complete!");
                        break;
                    }
                }
            }
        }

        // Cleanup session
        Ok(())
    }

    pub fn get_progress(&self) -> Arc<DownloadProgress> {
        Arc::clone(&self.progress)
    }

    pub fn cancel(&self) {
        self.progress.cancel();
        let _ = self.cancel_tx.send(());
    }

    pub fn pause(&self) {
        self.progress.pause();
    }

    pub fn resume(&self) {
        self.progress.resume();
    }
}

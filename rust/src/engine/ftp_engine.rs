//! FTP/SFTP Download Engine using suppaftp

use std::path::PathBuf;
use std::sync::Arc;
use std::time::Duration;
use anyhow::{anyhow, Context, Result};
use suppaftp::AsyncFtpStream;
use tokio::fs::{self, File};
use tokio::io::{AsyncWriteExt, BufWriter};
use tokio::sync::{broadcast, Semaphore};
use tracing::{debug, info, warn};

use crate::engine::http_engine::{DownloadConfig, DownloadProgress};
use crate::engine::segmenter::{Segment, Segmenter};

pub struct FtpDownloadEngine {
    config: DownloadConfig,
    progress: Arc<DownloadProgress>,
    cancel_tx: broadcast::Sender<()>,
}

impl FtpDownloadEngine {
    pub fn new(config: DownloadConfig) -> Result<Self> {
        let (cancel_tx, _) = broadcast::channel(1);
        Ok(Self {
            config,
            progress: Arc::new(DownloadProgress::new()),
            cancel_tx,
        })
    }

    /// Helper to establish connection and log in
    async fn connect_and_login(&self) -> Result<AsyncFtpStream> {
        let url = url::Url::parse(&self.config.url).context("Invalid FTP URL")?;
        let host = url.host_str().context("FTP URL is missing host name")?;
        let port = url.port().unwrap_or(21);
        
        let username = url.username();
        let password = url.password().unwrap_or("");
        
        let mut ftp = AsyncFtpStream::connect(format!("{}:{}", host, port))
            .await
            .context("Failed to connect to FTP server")?;

        if !username.is_empty() {
            ftp.login(username, password)
                .await
                .context("FTP authentication failed")?;
        } else {
            ftp.login("anonymous", "anonymous@aeroget.org")
                .await
                .context("FTP anonymous login failed")?;
        }

        ftp.transfer_type(suppaftp::types::FileType::Binary).await.context("Failed to set FTP binary transfer mode")?;
        Ok(ftp)
    }

    /// Starts the FTP download process
    pub async fn start(&self) -> Result<()> {
        info!("Starting FTP download: {}", self.config.filename);
        let url = url::Url::parse(&self.config.url).context("Invalid FTP URL")?;
        let path_str = percent_encoding::percent_decode_str(url.path())
            .decode_utf8_lossy()
            .to_string();

        let mut ftp = self.connect_and_login().await?;
        
        // Fetch file size
        let file_size = ftp.size(&path_str)
            .await
            .context("Failed to retrieve file size from FTP server")? as u64;
        
        self.progress.set_total(file_size);
        ftp.quit().await.ok(); // Close initial connection

        if self.config.connections > 1 && file_size > self.config.chunk_size {
            let seg = Segmenter::new(file_size, self.config.connections as u64, self.config.chunk_size);
            self.download_multi_thread(seg.compute_segments(), &path_str).await?
        } else {
            self.download_single_thread(&path_str).await?
        }

        info!("FTP download complete: {}", self.config.filename);
        Ok(())
    }

    async fn download_single_thread(&self, remote_path: &str) -> Result<()> {
        let final_path = PathBuf::from(&self.config.save_path).join(&self.config.filename);
        let file = File::create(&final_path).await?;
        let mut writer = BufWriter::new(file);

        let mut ftp = self.connect_and_login().await?;
        let mut reader = ftp.retr_as_stream(remote_path)
            .await
            .context("Failed to retrieve FTP file stream")?;

        let mut buffer = [0; 64 * 1024];
        loop {
            if self.progress.is_cancelled() {
                return Err(anyhow!("Cancelled"));
            }
            while self.progress.is_paused() {
                tokio::time::sleep(Duration::from_millis(100)).await;
            }

            use futures::io::AsyncReadExt;
            let bytes_read = reader.read(&mut buffer).await.context("FTP stream read error")?;
            if bytes_read == 0 {
                break;
            }

            writer.write_all(&buffer[..bytes_read]).await?;
            self.progress.add_downloaded(bytes_read as u64);
        }

        writer.flush().await?;
        ftp.finalize_retr_stream(reader).await.ok();
        ftp.quit().await.ok();
        Ok(())
    }

    async fn download_multi_thread(&self, segments: Vec<Segment>, remote_path: &str) -> Result<()> {
        let temp_dir = PathBuf::from(&self.config.save_path)
            .join(format!(".aeroget_tmp_{}", self.config.id));
        fs::create_dir_all(&temp_dir).await?;

        let semaphore = Arc::new(Semaphore::new(self.config.connections));
        let progress = Arc::clone(&self.progress);
        let mut tasks = Vec::new();

        for segment in segments {
            let temp_path = temp_dir.join(format!("seg_{:04}", segment.index));
            let progress = Arc::clone(&progress);
            let sem = Arc::clone(&semaphore);
            let mut cancel_rx = self.cancel_tx.subscribe();
            
            // Connect parameters
            let url_str = self.config.url.clone();
            let remote_path_str = remote_path.to_string();

            tasks.push(tokio::spawn(async move {
                let _permit = sem.acquire().await?;
                
                // Established connection inside thread
                let url = url::Url::parse(&url_str).context("Invalid FTP URL")?;
                let host = url.host_str().context("FTP host missing")?;
                let port = url.port().unwrap_or(21);
                let username = url.username();
                let password = url.password().unwrap_or("");
                
                let mut ftp = AsyncFtpStream::connect(format!("{}:{}", host, port))
                    .await
                    .context("Thread failed to connect to FTP")?;

                if !username.is_empty() {
                    ftp.login(username, password).await?;
                } else {
                    ftp.login("anonymous", "anonymous@aeroget.org").await?;
                }

                ftp.transfer_type(suppaftp::types::FileType::Binary).await?;
                
                // Restart transfer at byte offset (segmented resume support)
                ftp.resume_transfer(segment.start as usize).await.context("FTP REST command failed")?;

                let mut reader = ftp.retr_as_stream(&remote_path_str).await?;
                let file = File::create(&temp_path).await?;
                let mut writer = BufWriter::new(file);

                let mut buffer = [0; 64 * 1024];
                let mut downloaded_segment = 0u64;
                let segment_len = segment.end - segment.start + 1;

                loop {
                    tokio::select! {
                        bytes_read = futures::io::AsyncReadExt::read(&mut reader, &mut buffer) => {
                            let count = bytes_read.context("FTP read segment error")?;
                            if count == 0 {
                                break;
                            }

                            let to_write = if downloaded_segment + count as u64 > segment_len {
                                (segment_len - downloaded_segment) as usize
                            } else {
                                count
                            };

                            writer.write_all(&buffer[..to_write]).await?;
                            progress.add_downloaded(to_write as u64);
                            downloaded_segment += to_write as u64;

                            if downloaded_segment >= segment_len {
                                break;
                            }
                        },
                        _ = cancel_rx.recv() => {
                            return Err(anyhow!("Segment cancelled"));
                        }
                    }
                }

                writer.flush().await?;
                ftp.finalize_retr_stream(reader).await.ok();
                ftp.quit().await.ok();
                Ok(())
            }));
        }

        for task in tasks {
            task.await.map_err(|e| anyhow!("Task error: {}", e))??
        }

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

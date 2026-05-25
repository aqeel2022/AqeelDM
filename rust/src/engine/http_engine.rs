//! HTTP/HTTPS Multi-threaded Download Engine

use std::path::PathBuf;
use std::sync::Arc;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::time::{Duration, Instant};

use anyhow::{anyhow, Context, Result};
use reqwest::Client;
use tokio::fs::{self, File};
use tokio::io::{AsyncWriteExt, BufWriter};
use tokio::sync::{broadcast, Semaphore};
use tracing::{debug, error, info, warn};

use crate::engine::segmenter::{Segment, Segmenter};
use crate::engine::speed_optimizer::SpeedOptimizer;

#[derive(Debug, Clone)]
pub struct DownloadConfig {
    pub id: String,
    pub url: String,
    pub save_path: String,
    pub filename: String,
    pub connections: usize,
    pub headers: Vec<(String, String)>,
    pub speed_limit: Option<u64>,
    pub retry_count: u32,
    pub retry_delay_ms: u64,
    pub chunk_size: u64,
    pub timeout_secs: u64,
    pub proxy: Option<String>,
    pub download_type: String,
    pub video_format_id: Option<String>,
}

impl Default for DownloadConfig {
    fn default() -> Self {
        Self {
            id: String::new(),
            url: String::new(),
            save_path: String::new(),
            filename: String::new(),
            connections: 8,
            headers: Vec::new(),
            speed_limit: None,
            retry_count: 3,
            retry_delay_ms: 2000,
            chunk_size: 4 * 1024 * 1024,
            timeout_secs: 30,
            proxy: None,
            download_type: "http".to_string(),
            video_format_id: None,
        }
    }
}

#[derive(Debug)]
pub struct DownloadProgress {
    pub downloaded: AtomicU64,
    pub total_size: AtomicU64,
    pub speed_bps: AtomicU64,
    pub eta_secs: AtomicU64,
    pub is_cancelled: AtomicBool,
    pub is_paused: AtomicBool,
    pub start_time: Instant,
}

impl DownloadProgress {
    pub fn new() -> Self {
        Self {
            downloaded: AtomicU64::new(0),
            total_size: AtomicU64::new(0),
            speed_bps: AtomicU64::new(0),
            eta_secs: AtomicU64::new(0),
            is_cancelled: AtomicBool::new(false),
            is_paused: AtomicBool::new(false),
            start_time: Instant::now(),
        }
    }

    pub fn add_downloaded(&self, bytes: u64) { self.downloaded.fetch_add(bytes, Ordering::Relaxed); }
    pub fn set_total(&self, total: u64) { self.total_size.store(total, Ordering::SeqCst); }
    pub fn get_downloaded(&self) -> u64 { self.downloaded.load(Ordering::Relaxed) }
    pub fn get_total(&self) -> u64 { self.total_size.load(Ordering::Relaxed) }

    pub fn get_speed_bps(&self) -> u64 {
        let stored = self.speed_bps.load(Ordering::Relaxed);
        if stored > 0 {
            return stored;
        }
        let elapsed = self.start_time.elapsed().as_secs_f64();
        if elapsed < 0.001 { return 0; }
        (self.get_downloaded() as f64 / elapsed) as u64
    }

    pub fn get_eta_secs(&self) -> Option<u64> {
        let stored = self.eta_secs.load(Ordering::Relaxed);
        if stored > 0 {
            return Some(stored);
        }
        let remaining = self.get_total().saturating_sub(self.get_downloaded());
        let speed = self.get_speed_bps();
        if speed == 0 { None } else { Some(remaining / speed) }
    }

    pub fn cancel(&self) { self.is_cancelled.store(true, Ordering::SeqCst); }
    pub fn pause(&self) { self.is_paused.store(true, Ordering::SeqCst); }
    pub fn resume(&self) { self.is_paused.store(false, Ordering::SeqCst); }
    pub fn is_cancelled(&self) -> bool { self.is_cancelled.load(Ordering::SeqCst) }
    pub fn is_paused(&self) -> bool { self.is_paused.load(Ordering::SeqCst) }
}

impl Default for DownloadProgress {
    fn default() -> Self { Self::new() }
}

pub struct HttpDownloadEngine {
    config: DownloadConfig,
    client: Client,
    progress: Arc<DownloadProgress>,
    cancel_tx: broadcast::Sender<()>,
}

impl HttpDownloadEngine {
    pub fn new(config: DownloadConfig) -> Result<Self> {
        let mut builder = Client::builder()
            .timeout(Duration::from_secs(config.timeout_secs))
            .connect_timeout(Duration::from_secs(10))
            .tcp_keepalive(Duration::from_secs(60))
            .gzip(true)
            .user_agent("AeroGet/1.0");

        if let Some(proxy_url) = &config.proxy {
            let proxy = reqwest::Proxy::all(proxy_url).context("Invalid proxy URL")?;
            builder = builder.proxy(proxy);
        }

        let client = builder.build().context("Failed to build HTTP client")?;
        let (cancel_tx, _) = broadcast::channel(1);

        Ok(Self { config, client, progress: Arc::new(DownloadProgress::new()), cancel_tx })
    }

    pub async fn start(&self) -> Result<()> {
        info!("Starting download: {}", self.config.filename);
        let info = self.fetch_file_info().await?;

        if info.accept_ranges
            && info.content_length.is_some()
            && info.content_length.unwrap_or(0) > self.config.chunk_size
            && self.config.connections > 1
        {
            let total = info.content_length.unwrap();
            let seg = Segmenter::new(total, self.config.connections as u64, self.config.chunk_size);
            self.download_multi_thread(seg.compute_segments()).await?
        } else {
            self.download_single_thread().await?
        }

        info!("Download complete: {}", self.config.filename);
        Ok(())
    }

    async fn fetch_file_info(&self) -> Result<FileInfo> {
        let mut req = self.client.head(&self.config.url);
        for (k, v) in &self.config.headers { req = req.header(k, v); }
        
        let resp = match req.send().await {
            Ok(r) if r.status().is_success() => r,
            _ => {
                let mut req_get = self.client.get(&self.config.url);
                for (k, v) in &self.config.headers { req_get = req_get.header(k, v); }
                req_get.send().await.context("GET request failed after HEAD failure")?
            }
        };

        let content_length = resp.headers()
            .get(reqwest::header::CONTENT_LENGTH)
            .and_then(|v| v.to_str().ok())
            .and_then(|v| v.parse::<u64>().ok());

        let accept_ranges = resp.headers()
            .get(reqwest::header::ACCEPT_RANGES)
            .map(|v| v.to_str().unwrap_or("") == "bytes")
            .unwrap_or(false);

        if let Some(size) = content_length { self.progress.set_total(size); }

        Ok(FileInfo { content_length, accept_ranges, status: resp.status().as_u16() })
    }

    async fn download_multi_thread(&self, segments: Vec<Segment>) -> Result<()> {
        let temp_dir = PathBuf::from(&self.config.save_path)
            .join(format!(".aeroget_tmp_{}", self.config.id));
        fs::create_dir_all(&temp_dir).await?;

        let semaphore = Arc::new(Semaphore::new(self.config.connections));
        let progress = Arc::clone(&self.progress);
        let mut tasks = Vec::new();

        for segment in segments {
            let client = self.client.clone();
            let url = self.config.url.clone();
            let headers = self.config.headers.clone();
            let temp_path = temp_dir.join(format!("seg_{:04}", segment.index));
            let progress = Arc::clone(&progress);
            let sem = Arc::clone(&semaphore);
            let cancel_rx = self.cancel_tx.subscribe();
            let retry_count = self.config.retry_count;

            tasks.push(tokio::spawn(async move {
                let _permit = sem.acquire().await?;
                download_segment(client, url, headers, segment, temp_path, progress, cancel_rx, retry_count).await
            }));
        }

        for task in tasks {
            task.await.map_err(|e| anyhow!("Task error: {}", e))??
        }

        self.assemble_segments(&temp_dir).await?;
        fs::remove_dir_all(&temp_dir).await.ok();
        Ok(())
    }

    async fn download_single_thread(&self) -> Result<()> {
        let final_path = PathBuf::from(&self.config.save_path).join(&self.config.filename);
        let file = File::create(&final_path).await?;
        let mut writer = BufWriter::new(file);

        let mut req = self.client.get(&self.config.url);
        for (k, v) in &self.config.headers { req = req.header(k, v); }
        let response = req.send().await.context("GET request failed")?;

        use futures::StreamExt;
        let mut stream = response.bytes_stream();
        while let Some(chunk) = stream.next().await {
            if self.progress.is_cancelled() { return Err(anyhow!("Cancelled")); }
            while self.progress.is_paused() { tokio::time::sleep(Duration::from_millis(100)).await; }
            let chunk = chunk.context("Read error")?;
            self.progress.add_downloaded(chunk.len() as u64);
            writer.write_all(&chunk).await?;
        }
        writer.flush().await?;
        Ok(())
    }

    async fn assemble_segments(&self, temp_dir: &std::path::Path) -> Result<()> {
        let final_path = PathBuf::from(&self.config.save_path).join(&self.config.filename);
        let final_file = File::create(&final_path).await?;
        let mut writer = BufWriter::new(final_file);

        let mut rd = fs::read_dir(temp_dir).await?;
        let mut entries = Vec::new();
        while let Some(entry) = rd.next_entry().await? { entries.push(entry); }
        entries.sort_by_key(|e| e.file_name());

        for entry in entries {
            let data = fs::read(entry.path()).await?;
            writer.write_all(&data).await?;
        }
        writer.flush().await?;
        Ok(())
    }

    pub fn get_progress(&self) -> Arc<DownloadProgress> { Arc::clone(&self.progress) }
    pub fn cancel(&self) { self.progress.cancel(); let _ = self.cancel_tx.send(()); }
    pub fn pause(&self) { self.progress.pause(); }
    pub fn resume_download(&self) { self.progress.resume(); }
}

async fn download_segment(
    client: Client,
    url: String,
    headers: Vec<(String, String)>,
    segment: Segment,
    temp_path: PathBuf,
    progress: Arc<DownloadProgress>,
    mut cancel_rx: broadcast::Receiver<()>,
    retry_count: u32,
) -> Result<()> {
    let range = format!("bytes={}-{}", segment.start, segment.end);

    for attempt in 0..retry_count {
        if attempt > 0 {
            tokio::time::sleep(Duration::from_millis(1000 * 2u64.pow(attempt - 1))).await;
            debug!("Retry segment {} attempt {}", segment.index, attempt + 1);
        }

        let mut req = client.get(&url).header("Range", &range);
        for (k, v) in &headers { req = req.header(k, v); }

        match req.send().await {
            Ok(response) => {
                let file = File::create(&temp_path).await?;
                let mut writer = BufWriter::new(file);
                use futures::StreamExt;
                let mut stream = response.bytes_stream();

                loop {
                    tokio::select! {
                        chunk = stream.next() => match chunk {
                            Some(Ok(data)) => {
                                if progress.is_cancelled() { return Err(anyhow!("Cancelled")); }
                                while progress.is_paused() { tokio::time::sleep(Duration::from_millis(100)).await; }
                                progress.add_downloaded(data.len() as u64);
                                writer.write_all(&data).await?;
                            }
                            Some(Err(e)) => { warn!("Seg {} chunk err: {}", segment.index, e); break; }
                            None => { writer.flush().await?; return Ok(()); }
                        },
                        _ = cancel_rx.recv() => { return Err(anyhow!("Cancelled by signal")); }
                    }
                }
            }
            Err(e) => warn!("Seg {} req failed: {}", segment.index, e),
        }
    }
    Err(anyhow!("Segment {} failed after retries", segment.index))
}

#[derive(Debug)]
struct FileInfo {
    content_length: Option<u64>,
    accept_ranges: bool,
    status: u16,
}

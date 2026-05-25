use std::collections::HashMap;
use std::sync::Arc;
use std::sync::atomic::Ordering;
use std::sync::OnceLock;
use std::time::Duration;
use std::process::Stdio;
use anyhow::{anyhow, Context, Result};
use tokio::sync::Mutex;
use tokio::process::Command;
use tokio::io::{AsyncBufReadExt, BufReader};
use tracing::{error, info};
use regex::Regex;

use crate::engine::http_engine::{DownloadConfig, HttpDownloadEngine};

#[derive(Debug, Clone)]
pub struct DownloadProgressSnapshot {
    pub id: String,
    pub downloaded: u64,
    pub total_size: u64,
    pub speed_bps: u64,
    pub eta_secs: Option<u64>,
    pub is_paused: bool,
    pub is_cancelled: bool,
}

#[derive(Debug, Clone)]
pub struct FinishedDownloadBridge {
    pub id: String,
    pub is_success: bool,
    pub error_message: Option<String>,
}

pub struct DownloadManager {
    engines: Arc<Mutex<HashMap<String, Arc<HttpDownloadEngine>>>>,
    video_progress: Arc<Mutex<HashMap<String, Arc<crate::engine::http_engine::DownloadProgress>>>>,
    finished: Arc<Mutex<Vec<FinishedDownloadBridge>>>,
}

impl DownloadManager {
    pub fn new() -> Self {
        Self {
            engines: Arc::new(Mutex::new(HashMap::new())),
            video_progress: Arc::new(Mutex::new(HashMap::new())),
            finished: Arc::new(Mutex::new(Vec::new())),
        }
    }

    /// Starts a download by building the engine and spawning the download task
    pub async fn start_download(&self, config: DownloadConfig) -> Result<()> {
        let id = config.id.clone();

        // Purge any stale 'finished' record from a previous run with the same ID.
        // This prevents an old finished entry from immediately marking the re-download as done.
        {
            let mut finished = self.finished.lock().await;
            finished.retain(|f| f.id != id);
        }
        
        // Dynamic Route: Spawn yt-dlp muxed downloader if it's a video platform URL
        if config.download_type == "video" {
            info!("Spawning yt-dlp video downloader for ID: {}", id);
            return self.start_video_download(config).await;
        }

        info!("Registering and starting HTTP download ID: {}", id);
        let engine = Arc::new(HttpDownloadEngine::new(config)?);
        
        {
            let mut engines = self.engines.lock().await;
            engines.insert(id.clone(), Arc::clone(&engine));
        }

        let engines_clone = Arc::clone(&self.engines);
        let finished_clone = Arc::clone(&self.finished);
        let id_clone = id.clone();
        
        // Spawn the HTTP download in a Tokio thread
        tokio::spawn(async move {
            let res = engine.start().await;
            
            let finished_item = match &res {
                Ok(_) => FinishedDownloadBridge {
                    id: id_clone.clone(),
                    is_success: true,
                    error_message: None,
                },
                Err(e) => FinishedDownloadBridge {
                    id: id_clone.clone(),
                    is_success: false,
                    error_message: Some(e.to_string()),
                },
            };

            {
                let mut finished = finished_clone.lock().await;
                finished.push(finished_item);
            }

            // Clean up the engine from active list when done
            let mut engines = engines_clone.lock().await;
            engines.remove(&id_clone);
        });

        Ok(())
    }

    /// Spawn a yt-dlp subprocess with sound muxing, updating dynamic atomic progress metrics
    async fn start_video_download(&self, config: DownloadConfig) -> Result<()> {
        let id = config.id.clone();
        let progress = Arc::new(crate::engine::http_engine::DownloadProgress::new());

        {
            let mut vp = self.video_progress.lock().await;
            vp.insert(id.clone(), Arc::clone(&progress));
        }

        let finished_clone = Arc::clone(&self.finished);
        let vp_clone = Arc::clone(&self.video_progress);
        let id_clone = id.clone();

        tokio::spawn(async move {
            let res = async {
                let ytdlp_name = if cfg!(windows) { "yt-dlp.exe" } else { "yt-dlp" };
                let ytdlp_path = std::path::PathBuf::from(ytdlp_name);

                // Use the exact format requested, but append best audio to ensure video-only formats have sound.
                // We fallback to best[ext=mp4]/best to avoid ffmpeg requirements when no format is specified.
                let format_arg = match &config.video_format_id {
                    Some(f) => {
                        if !f.contains("+") {
                            format!("{}+bestaudio[ext=m4a]/bestaudio/{}", f, f)
                        } else {
                            f.clone()
                        }
                    },
                    None => "best[ext=mp4]/best".to_string(),
                };

                let separator = if cfg!(windows) { "\\" } else { "/" };
                let final_output = format!("{}{}{}", config.save_path, separator, config.filename);

                let ext = config.filename.split('.').last().unwrap_or("mp4");

                let mut child = Command::new(&ytdlp_path);
                #[cfg(target_os = "windows")]
                {
                    use std::os::windows::process::CommandExt;
                    child.creation_flags(0x08000000);
                }
                
                let mut child = child
                    .args([
                        "-f", &format_arg,
                        "-o", &final_output,
                        "--merge-output-format", ext,
                        "--newline",
                        "--no-playlist",
                        &config.url,
                    ])
                    .stdout(Stdio::piped())
                    .stderr(Stdio::piped())
                    .spawn()
                    .context("Failed to spawn yt-dlp process")?;

                let stdout = child.stdout.take().context("Failed to get stdout")?;
                let stderr = child.stderr.take().context("Failed to get stderr")?;
                
                // Consume stderr to prevent pipe buffer deadlock and log errors
                tokio::spawn(async move {
                    let mut stderr_reader = BufReader::new(stderr).lines();
                    while let Ok(Some(line)) = stderr_reader.next_line().await {
                        error!("yt-dlp stderr: {}", line);
                    }
                });

                let mut reader = BufReader::new(stdout).lines();

                while let Ok(Some(line)) = reader.next_line().await {
                    if progress.is_cancelled() {
                        let _ = child.kill().await;
                        return Err(anyhow!("Cancelled"));
                    }
                    while progress.is_paused() {
                        tokio::time::sleep(Duration::from_millis(100)).await;
                    }
                    parse_ytdlp_line(&line, &progress);
                }

                let status = child.wait().await?;
                if !status.success() {
                    return Err(anyhow!("yt-dlp subprocess exited with failure"));
                }

                Ok(())
            }.await;

            let finished_item = match &res {
                Ok(_) => FinishedDownloadBridge {
                    id: id_clone.clone(),
                    is_success: true,
                    error_message: None,
                },
                Err(e) => FinishedDownloadBridge {
                    id: id_clone.clone(),
                    is_success: false,
                    error_message: Some(e.to_string()),
                },
            };

            {
                let mut finished = finished_clone.lock().await;
                finished.push(finished_item);
            }

            let mut vp = vp_clone.lock().await;
            vp.remove(&id_clone);
        });

        Ok(())
    }

    /// Pause an active download
    pub async fn pause_download(&self, id: &str) -> Result<()> {
        let engines = self.engines.lock().await;
        if let Some(engine) = engines.get(id) {
            engine.pause();
            info!("Paused HTTP download: {}", id);
            return Ok(());
        }
        
        let vp = self.video_progress.lock().await;
        if let Some(progress) = vp.get(id) {
            progress.pause();
            info!("Paused video download: {}", id);
            return Ok(());
        }

        Err(anyhow!("Active download ID {} not found", id))
    }

    /// Resume a paused download
    pub async fn resume_download(&self, id: &str) -> Result<()> {
        let engines = self.engines.lock().await;
        if let Some(engine) = engines.get(id) {
            engine.resume_download();
            info!("Resumed HTTP download: {}", id);
            return Ok(());
        }

        let vp = self.video_progress.lock().await;
        if let Some(progress) = vp.get(id) {
            progress.resume();
            info!("Resumed video download: {}", id);
            return Ok(());
        }

        Err(anyhow!("Active download ID {} not found", id))
    }

    /// Cancel a download
    pub async fn cancel_download(&self, id: &str) -> Result<()> {
        let mut engines = self.engines.lock().await;
        if let Some(engine) = engines.remove(id) {
            engine.cancel();
            info!("Cancelled and removed HTTP download: {}", id);
            return Ok(());
        }

        let mut vp = self.video_progress.lock().await;
        if let Some(progress) = vp.remove(id) {
            progress.cancel();
            info!("Cancelled and removed video download: {}", id);
            return Ok(());
        }

        Err(anyhow!("Active download ID {} not found", id))
    }

    /// Get current progress snapshot for an active download
    pub async fn get_progress(&self, id: &str) -> Option<DownloadProgressSnapshot> {
        {
            let engines = self.engines.lock().await;
            if let Some(engine) = engines.get(id) {
                let prog = engine.get_progress();
                return Some(DownloadProgressSnapshot {
                    id: id.to_string(),
                    downloaded: prog.get_downloaded(),
                    total_size: prog.get_total(),
                    speed_bps: prog.get_speed_bps(),
                    eta_secs: prog.get_eta_secs(),
                    is_paused: prog.is_paused(),
                    is_cancelled: prog.is_cancelled(),
                });
            }
        }
        
        let vp = self.video_progress.lock().await;
        let prog = vp.get(id)?;
        Some(DownloadProgressSnapshot {
            id: id.to_string(),
            downloaded: prog.get_downloaded(),
            total_size: prog.get_total(),
            speed_bps: prog.get_speed_bps(),
            eta_secs: prog.get_eta_secs(),
            is_paused: prog.is_paused(),
            is_cancelled: prog.is_cancelled(),
        })
    }

    /// Get progress snapshots of all active downloads
    pub async fn get_all_active_progress(&self) -> Vec<DownloadProgressSnapshot> {
        let mut snapshots = Vec::new();
        
        {
            let engines = self.engines.lock().await;
            for (id, engine) in engines.iter() {
                let prog = engine.get_progress();
                snapshots.push(DownloadProgressSnapshot {
                    id: id.clone(),
                    downloaded: prog.get_downloaded(),
                    total_size: prog.get_total(),
                    speed_bps: prog.get_speed_bps(),
                    eta_secs: prog.get_eta_secs(),
                    is_paused: prog.is_paused(),
                    is_cancelled: prog.is_cancelled(),
                });
            }
        }

        let vp = self.video_progress.lock().await;
        for (id, prog) in vp.iter() {
            snapshots.push(DownloadProgressSnapshot {
                id: id.clone(),
                downloaded: prog.get_downloaded(),
                total_size: prog.get_total(),
                speed_bps: prog.get_speed_bps(),
                eta_secs: prog.get_eta_secs(),
                is_paused: prog.is_paused(),
                is_cancelled: prog.is_cancelled(),
            });
        }
        
        snapshots
    }

    /// Retrieve and clear the list of finished downloads
    pub async fn take_finished_downloads(&self) -> Vec<FinishedDownloadBridge> {
        let mut finished = self.finished.lock().await;
        std::mem::take(&mut *finished)
    }
}

/// Parses the newline outputs generated by the yt-dlp --newline subcommand
fn parse_ytdlp_line(line: &str, progress: &crate::engine::http_engine::DownloadProgress) {
    let line = line.trim();
    if !line.starts_with("[download]") { return; }

    static RE_PERCENT: OnceLock<Regex> = OnceLock::new();
    let re_percent = RE_PERCENT.get_or_init(|| {
        Regex::new(r"(\d+\.\d+|\d+)%").unwrap()
    });

    static RE_SIZE: OnceLock<Regex> = OnceLock::new();
    let re_size = RE_SIZE.get_or_init(|| {
        Regex::new(r"of\s+~?(\d+\.\d+|\d+)\s*([kKmMgGtT]?[iI]?[bB])").unwrap()
    });

    static RE_SPEED: OnceLock<Regex> = OnceLock::new();
    let re_speed = RE_SPEED.get_or_init(|| {
        Regex::new(r"at\s+~?(\d+\.\d+|\d+)\s*([kKmMgGtT]?[iI]?[bB]/s)").unwrap()
    });

    static RE_ETA: OnceLock<Regex> = OnceLock::new();
    let re_eta = RE_ETA.get_or_init(|| {
        Regex::new(r"ETA\s+(\d+:\d+:\d+|\d+:\d+)").unwrap()
    });

    // 1. Sniff total file size
    if let Some(caps) = re_size.captures(line) {
        if let (Some(num_cap), Some(unit_cap)) = (caps.get(1), caps.get(2)) {
            if let Ok(num) = num_cap.as_str().parse::<f64>() {
                let unit = unit_cap.as_str().to_lowercase();
                let bytes = match unit.as_str() {
                    "kib" | "kb" => num * 1024.0,
                    "mib" | "mb" => num * 1024.0 * 1024.0,
                    "gib" | "gb" => num * 1024.0 * 1024.0 * 1024.0,
                    "tib" | "tb" => num * 1024.0 * 1024.0 * 1024.0 * 1024.0,
                    _ => num,
                } as u64;
                let current_total = progress.get_total();
                if bytes > current_total {
                    progress.set_total(bytes);
                }
            }
        }
    }

    // 2. Sniff percentage and calculate downloaded bytes
    if let Some(caps) = re_percent.captures(line) {
        if let Some(pct_cap) = caps.get(1) {
            if let Ok(pct) = pct_cap.as_str().parse::<f64>() {
                let total = progress.get_total();
                if total > 0 {
                    let downloaded = (total as f64 * (pct / 100.0)) as u64;
                    progress.downloaded.store(downloaded, Ordering::SeqCst);
                }
            }
        }
    }

    // 3. Sniff speed
    if let Some(caps) = re_speed.captures(line) {
        if let (Some(num_cap), Some(unit_cap)) = (caps.get(1), caps.get(2)) {
            if let Ok(num) = num_cap.as_str().parse::<f64>() {
                let unit = unit_cap.as_str().to_lowercase();
                let bps = match unit.as_str() {
                    "kib/s" | "kb/s" => num * 1024.0,
                    "mib/s" | "mb/s" => num * 1024.0 * 1024.0,
                    "gib/s" | "gb/s" => num * 1024.0 * 1024.0 * 1024.0,
                    _ => num,
                } as u64;
                progress.speed_bps.store(bps, Ordering::SeqCst);
            }
        }
    } else if line.contains("Unknown speed") {
        progress.speed_bps.store(0, Ordering::SeqCst);
    }

    // 4. Sniff ETA
    if let Some(caps) = re_eta.captures(line) {
        if let Some(eta_cap) = caps.get(1) {
            let eta_str = eta_cap.as_str();
            let parts: Vec<&str> = eta_str.split(':').collect();
            let seconds = match parts.len() {
                2 => {
                    let m = parts[0].parse::<u64>().unwrap_or(0);
                    let s = parts[1].parse::<u64>().unwrap_or(0);
                    m * 60 + s
                }
                3 => {
                    let h = parts[0].parse::<u64>().unwrap_or(0);
                    let m = parts[1].parse::<u64>().unwrap_or(0);
                    let s = parts[2].parse::<u64>().unwrap_or(0);
                    h * 3600 + m * 60 + s
                }
                _ => 0,
            };
            if seconds > 0 {
                progress.eta_secs.store(seconds, Ordering::SeqCst);
            }
        }
    }
}

impl Default for DownloadManager {
    fn default() -> Self {
        Self::new()
    }
}

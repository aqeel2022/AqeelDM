//! Download API exposed to Flutter via FFI

use std::sync::OnceLock;
use crate::engine::http_engine::DownloadConfig;
use crate::manager::download_manager::DownloadManager;

/// Bridge structure for download configuration
#[derive(Debug, Clone)]
pub struct DownloadConfigBridge {
    pub id: String,
    pub url: String,
    pub save_path: String,
    pub filename: String,
    pub connections: u32,
    pub speed_limit: Option<u64>,
    pub headers: Vec<(String, String)>,
    pub proxy: Option<String>,
    pub download_type: String,
    pub video_format_id: Option<String>,
}

/// Bridge structure for download progress updates
#[derive(Debug, Clone)]
pub struct DownloadProgressBridge {
    pub id: String,
    pub downloaded: u64,
    pub total_size: u64,
    pub speed_bps: u64,
    pub eta_secs: Option<u64>,
    pub is_paused: bool,
    pub is_cancelled: bool,
}

/// Retrieves the global singleton instance of the download manager
fn get_manager() -> &'static DownloadManager {
    static MANAGER: OnceLock<DownloadManager> = OnceLock::new();
    MANAGER.get_or_init(DownloadManager::new)
}

/// Start a download
pub async fn start_download(config: DownloadConfigBridge) -> Result<(), String> {
    let internal_config = DownloadConfig {
        id: config.id,
        url: config.url,
        save_path: config.save_path,
        filename: config.filename,
        connections: config.connections as usize,
        headers: config.headers,
        speed_limit: config.speed_limit,
        proxy: config.proxy,
        download_type: config.download_type,
        video_format_id: config.video_format_id,
        ..Default::default()
    };

    get_manager()
        .start_download(internal_config)
        .await
        .map_err(|e| e.to_string())
}

/// Pause an active download
pub async fn pause_download(id: String) -> Result<(), String> {
    get_manager()
        .pause_download(&id)
        .await
        .map_err(|e| e.to_string())
}

/// Resume a paused download
pub async fn resume_download(id: String) -> Result<(), String> {
    get_manager()
        .resume_download(&id)
        .await
        .map_err(|e| e.to_string())
}

/// Cancel a download
pub async fn cancel_download(id: String) -> Result<(), String> {
    get_manager()
        .cancel_download(&id)
        .await
        .map_err(|e| e.to_string())
}

/// Query progress of an active download
pub async fn get_download_progress(id: String) -> Option<DownloadProgressBridge> {
    get_manager()
        .get_progress(&id)
        .await
        .map(|p| DownloadProgressBridge {
            id: p.id,
            downloaded: p.downloaded,
            total_size: p.total_size,
            speed_bps: p.speed_bps,
            eta_secs: p.eta_secs,
            is_paused: p.is_paused,
            is_cancelled: p.is_cancelled,
        })
}

/// Query progress of all active downloads
pub async fn get_all_active_downloads() -> Vec<DownloadProgressBridge> {
    get_manager()
        .get_all_active_progress()
        .await
        .into_iter()
        .map(|p| DownloadProgressBridge {
            id: p.id,
            downloaded: p.downloaded,
            total_size: p.total_size,
            speed_bps: p.speed_bps,
            eta_secs: p.eta_secs,
            is_paused: p.is_paused,
            is_cancelled: p.is_cancelled,
        })
        .collect()
}

#[derive(Debug, Clone)]
pub struct VideoFormatBridge {
    pub format_id: String,
    pub url: Option<String>,
    pub ext: String,
    pub resolution: Option<String>,
    pub filesize: Option<u64>,
    pub format_note: Option<String>,
}

#[derive(Debug, Clone)]
pub struct UrlMetadataBridge {
    pub filename: String,
    pub file_size: Option<u64>,
    pub is_video: bool,
    pub title: Option<String>,
    pub video_formats: Vec<VideoFormatBridge>,
    pub thumbnail: Option<String>,
}

fn get_resolution_rank_and_label(resolution: &str, format_note: &str) -> (i32, String) {
    let res_lower = resolution.to_lowercase();
    let note_lower = format_note.to_lowercase();
    
    if res_lower.contains("3840x2160") || res_lower.contains("2160") || note_lower.contains("2160") {
        (8, "4K (2160p)".to_string())
    } else if res_lower.contains("2560x1440") || res_lower.contains("1440") || note_lower.contains("1440") {
        (7, "2K (1440p)".to_string())
    } else if res_lower.contains("1920x1080") || res_lower.contains("1080") || note_lower.contains("1080") {
        (6, "Full HD (1080p)".to_string())
    } else if res_lower.contains("1280x720") || res_lower.contains("720") || note_lower.contains("720") {
        (5, "HD (720p)".to_string())
    } else if res_lower.contains("854x480") || res_lower.contains("640x480") || res_lower.contains("480") || note_lower.contains("480") {
        (4, "SD (480p)".to_string())
    } else if res_lower.contains("640x360") || res_lower.contains("360") || note_lower.contains("360") {
        (3, "SD (360p)".to_string())
    } else if res_lower.contains("426x240") || res_lower.contains("240") || note_lower.contains("240") {
        (2, "Low (240p)".to_string())
    } else if res_lower.contains("256x144") || res_lower.contains("144") || note_lower.contains("144") {
        (1, "Low (144p)".to_string())
    } else {
        (0, resolution.to_string())
    }
}

/// Unified metadata sniffer for any URL (video links or direct download files)
pub async fn extract_url_metadata(url: String) -> Result<UrlMetadataBridge, String> {
    // 1. Check if it's a direct file format path (fast fallback to direct download)
    let is_direct_file = url.split('?').next().unwrap_or("").contains('.') && {
        let ext = url.split('?').next().unwrap_or("").split('.').last().unwrap_or("").to_lowercase();
        vec!["zip", "rar", "7z", "pdf", "exe", "msi", "dmg", "deb", "pkg", "png", "jpg", "jpeg", "iso", "tar", "gz"]
            .contains(&ext.as_str())
    };

    if !is_direct_file {
        // Attempt video extraction using yt-dlp
        let ytdlp_name = if cfg!(windows) { "yt-dlp.exe" } else { "yt-dlp" };
        let ytdlp_path = std::path::PathBuf::from(ytdlp_name);
        let runner = crate::video::ytdlp_runner::YtDlpRunner::new(ytdlp_path);

        match runner.get_video_info(&url).await {
            Ok(info) => {
                let mut unique_formats: std::collections::HashMap<(String, String), (i32, VideoFormatBridge)> = std::collections::HashMap::new();

            for f in info.formats.into_iter() {
                // Must be standard extension: mp4 or webm
                let ext = f.ext.to_lowercase();
                if ext != "mp4" && ext != "webm" {
                    continue;
                }

                // Filter out storyboards
                let format_note = f.format_note.as_deref().unwrap_or("");
                if format_note.to_lowercase().contains("storyboard") {
                    continue;
                }

                let res_str = f.resolution.as_deref().unwrap_or("");
                let (rank, label) = get_resolution_rank_and_label(res_str, format_note);

                let estimated_size = match (f.filesize.or(f.filesize_approx), f.tbr, info.duration) {
                    (Some(sz), _, _) => Some(sz),
                    (None, Some(tbr), Some(dur)) => {
                        let est = (tbr * 125.0 * dur) as u64;
                        if est > 0 { Some(est) } else { None }
                    }
                    _ => None,
                };

                let bridge = VideoFormatBridge {
                    format_id: f.format_id,
                    url: f.url,
                    ext: ext.clone(),
                    resolution: Some(label.clone()),
                    filesize: estimated_size,
                    format_note: f.format_note,
                };

                // Insert into HashMap. Since info.formats is ordered from lowest to highest quality by yt-dlp,
                // overwriting ensures the highest quality format for this resolution and extension is kept.
                unique_formats.insert((label, ext), (rank, bridge));
            }

            let mut sorted_formats: Vec<VideoFormatBridge> = unique_formats.into_values()
                .map(|(_, b)| b)
                .collect();

            // Sort sorted_formats by rank descending (highest first)
            sorted_formats.sort_by(|a, b| {
                let a_res = a.resolution.as_deref().unwrap_or("");
                let a_note = a.format_note.as_deref().unwrap_or("");
                let (a_rank, _) = get_resolution_rank_and_label(a_res, a_note);

                let b_res = b.resolution.as_deref().unwrap_or("");
                let b_note = b.format_note.as_deref().unwrap_or("");
                let (b_rank, _) = get_resolution_rank_and_label(b_res, b_note);

                match b_rank.cmp(&a_rank) {
                    std::cmp::Ordering::Equal => {
                        let a_ext = &a.ext;
                        let b_ext = &b.ext;
                        if a_ext == "mp4" && b_ext == "webm" {
                            std::cmp::Ordering::Less
                        } else if a_ext == "webm" && b_ext == "mp4" {
                            std::cmp::Ordering::Greater
                        } else {
                            a_ext.cmp(b_ext)
                        }
                    }
                    other => other,
                }
            });

            // Build a clean default filename from title
            let clean_title = info.title.chars()
                .map(|c| if c.is_alphanumeric() || c == ' ' || c == '-' || c == '_' { c } else { '_' })
                .collect::<String>();
            let filename = format!("{}.mp4", clean_title);

            return Ok(UrlMetadataBridge {
                filename,
                file_size: None,
                is_video: true,
                title: Some(info.title),
                video_formats: sorted_formats,
                thumbnail: info.thumbnail,
            });
            }
            Err(e) => {
                if url.contains("youtube.com") || url.contains("youtu.be") {
                    return Err(format!("YouTube Error: {}", e));
                }
            }
        }
    }

    // 2. Perform HTTP header sniffing for direct files
    let (name, size) = get_http_metadata(&url).await;
    Ok(UrlMetadataBridge {
        filename: name,
        file_size: size,
        is_video: false,
        title: None,
        video_formats: vec![],
        thumbnail: None,
    })
}

async fn get_http_metadata(url: &str) -> (String, Option<u64>) {
    let client = reqwest::Client::builder()
        .timeout(std::time::Duration::from_secs(5))
        .build()
        .unwrap_or_default();
    
    // Fallback filename from url path
    let url_filename = url.split('/').last()
        .and_then(|s| s.split('?').next())
        .unwrap_or("download")
        .to_string();
        
    let name_decoded = percent_encoding::percent_decode_str(&url_filename)
        .decode_utf8_lossy()
        .into_owned();

    let mut name = name_decoded;
    let mut size = None;

    if let Ok(res) = client.head(url).send().await {
        if let Some(len) = res.headers().get(reqwest::header::CONTENT_LENGTH) {
            if let Ok(len_str) = len.to_str() {
                size = len_str.parse::<u64>().ok();
            }
        }
        if let Some(cd) = res.headers().get(reqwest::header::CONTENT_DISPOSITION) {
            if let Ok(cd_str) = cd.to_str() {
                if let Some(parsed) = parse_content_disposition(cd_str) {
                    name = parsed;
                }
            }
        }
    } else if let Ok(res) = client.get(url).send().await {
        if let Some(len) = res.headers().get(reqwest::header::CONTENT_LENGTH) {
            if let Ok(len_str) = len.to_str() {
                size = len_str.parse::<u64>().ok();
            }
        }
        if let Some(cd) = res.headers().get(reqwest::header::CONTENT_DISPOSITION) {
            if let Ok(cd_str) = cd.to_str() {
                if let Some(parsed) = parse_content_disposition(cd_str) {
                    name = parsed;
                }
            }
        }
    }

    (name, size)
}

fn parse_content_disposition(cd_str: &str) -> Option<String> {
    if let Some(pos) = cd_str.find("filename=") {
        let val = cd_str[pos + 9..].trim_matches(|c| c == '"' || c == '\'');
        let parsed = if let Some(end) = val.find(';') {
            val[..end].to_string()
        } else {
            val.to_string()
        };
        return Some(parsed);
    }
    None
}

#[derive(Debug, Clone)]
pub struct FinishedDownloadBridge {
    pub id: String,
    pub is_success: bool,
    pub error_message: Option<String>,
}

/// Polls and consumes the list of recently finished (completed or failed) downloads
pub async fn get_finished_downloads() -> Vec<FinishedDownloadBridge> {
    get_manager()
        .take_finished_downloads()
        .await
        .into_iter()
        .map(|f| FinishedDownloadBridge {
            id: f.id,
            is_success: f.is_success,
            error_message: f.error_message,
        })
        .collect()
}



//! Resume support for interrupted downloads
//!
//! Manages saving and restoring download state (segment progress)
//! so that interrupted downloads can be resumed.

use std::collections::HashMap;
use serde::{Deserialize, Serialize};

/// Saved state for a resumable download
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ResumeState {
    pub download_id: String,
    pub url: String,
    pub filename: String,
    pub total_size: u64,
    pub segments: Vec<SegmentState>,
    pub saved_at: String, // ISO 8601 timestamp
}

/// State of a single download segment
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SegmentState {
    pub index: usize,
    pub start: u64,
    pub end: u64,
    pub downloaded: u64,
    pub completed: bool,
    pub temp_file: Option<String>,
}

impl ResumeState {
    /// Get total bytes already downloaded across all segments
    pub fn total_downloaded(&self) -> u64 {
        self.segments.iter().map(|s| s.downloaded).sum()
    }

    /// Get list of incomplete segments
    pub fn incomplete_segments(&self) -> Vec<&SegmentState> {
        self.segments.iter().filter(|s| !s.completed).collect()
    }

    /// Check if download is fully complete
    pub fn is_complete(&self) -> bool {
        self.segments.iter().all(|s| s.completed)
    }
}

/// Manages resume state persistence
pub struct ResumeManager {
    state_dir: String,
}

impl ResumeManager {
    pub fn new(state_dir: String) -> Self {
        Self { state_dir }
    }

    /// Save resume state to disk
    pub async fn save(&self, state: &ResumeState) -> anyhow::Result<()> {
        let path = format!("{}/{}.resume.json", self.state_dir, state.download_id);
        let json = serde_json::to_string_pretty(state)?;
        tokio::fs::write(&path, json).await?;
        Ok(())
    }

    /// Load resume state from disk
    pub async fn load(&self, download_id: &str) -> anyhow::Result<Option<ResumeState>> {
        let path = format!("{}/{}.resume.json", self.state_dir, download_id);
        match tokio::fs::read_to_string(&path).await {
            Ok(json) => Ok(Some(serde_json::from_str(&json)?)),
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => Ok(None),
            Err(e) => Err(e.into()),
        }
    }

    /// Delete resume state (cleanup after completion)
    pub async fn delete(&self, download_id: &str) -> anyhow::Result<()> {
        let path = format!("{}/{}.resume.json", self.state_dir, download_id);
        tokio::fs::remove_file(&path).await.ok();
        Ok(())
    }
}

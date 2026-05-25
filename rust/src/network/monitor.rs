//! Real-time network monitor
//!
//! Tracks download/upload speeds across all active downloads.

use std::collections::VecDeque;
use std::sync::Arc;
use std::time::{Duration, Instant};
use tokio::sync::RwLock;

const HISTORY_SIZE: usize = 60; // 60 seconds of history

/// Network speed sample
#[derive(Debug, Clone)]
struct SpeedSample {
    timestamp: Instant,
    bytes: u64,
}

/// Global network monitor — aggregates speeds from all downloads
pub struct NetworkMonitor {
    samples: Arc<RwLock<VecDeque<SpeedSample>>>,
    total_downloaded: Arc<std::sync::atomic::AtomicU64>,
}

impl NetworkMonitor {
    pub fn new() -> Self {
        Self {
            samples: Arc::new(RwLock::new(VecDeque::with_capacity(HISTORY_SIZE))),
            total_downloaded: Arc::new(std::sync::atomic::AtomicU64::new(0)),
        }
    }

    /// Record bytes received
    pub async fn record_bytes(&self, bytes: u64) {
        use std::sync::atomic::Ordering;
        self.total_downloaded.fetch_add(bytes, Ordering::Relaxed);

        let mut samples = self.samples.write().await;
        samples.push_back(SpeedSample { timestamp: Instant::now(), bytes });
        
        // Keep only last 60 seconds
        let cutoff = Instant::now() - Duration::from_secs(60);
        while samples.front().map(|s| s.timestamp < cutoff).unwrap_or(false) {
            samples.pop_front();
        }
    }

    /// Get current download speed in bytes/sec
    pub async fn current_speed_bps(&self) -> u64 {
        let samples = self.samples.read().await;
        if samples.len() < 2 {
            return 0;
        }
        let total: u64 = samples.iter().map(|s| s.bytes).sum();
        let window = samples.back().unwrap().timestamp
            .duration_since(samples.front().unwrap().timestamp)
            .as_secs_f64();
        if window < 0.01 { return 0; }
        (total as f64 / window) as u64
    }

    /// Get speed history as a vector of bytes/sec values
    pub async fn speed_history(&self) -> Vec<u64> {
        let samples = self.samples.read().await;
        samples.iter().map(|s| s.bytes).collect()
    }

    /// Get total bytes downloaded in this session
    pub fn total_downloaded(&self) -> u64 {
        use std::sync::atomic::Ordering;
        self.total_downloaded.load(Ordering::Relaxed)
    }
}

impl Default for NetworkMonitor {
    fn default() -> Self { Self::new() }
}

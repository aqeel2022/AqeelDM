//! Bandwidth/speed limiter
//!
//! Implements token bucket algorithm for rate limiting download speed.

use std::time::{Duration, Instant};
use tokio::time::sleep;

/// Token bucket bandwidth limiter
pub struct BandwidthLimiter {
    limit_bps: Option<u64>, // None = unlimited
    tokens: f64,
    last_refill: Instant,
    bucket_size: f64,
}

impl BandwidthLimiter {
    /// Create a new bandwidth limiter
    /// `limit_bps`: bytes per second limit (None for unlimited)
    pub fn new(limit_bps: Option<u64>) -> Self {
        let bucket = limit_bps.unwrap_or(0) as f64;
        Self {
            limit_bps,
            tokens: bucket,
            last_refill: Instant::now(),
            bucket_size: bucket,
        }
    }

    /// Update the speed limit
    pub fn set_limit(&mut self, limit_bps: Option<u64>) {
        self.limit_bps = limit_bps;
        self.bucket_size = limit_bps.unwrap_or(0) as f64;
        self.tokens = self.bucket_size;
    }

    /// Wait until `bytes` can be sent according to rate limit
    pub async fn acquire(&mut self, bytes: usize) {
        if self.limit_bps.is_none() {
            return; // No limit
        }

        let limit = self.limit_bps.unwrap() as f64;
        if limit <= 0.0 {
            return;
        }

        // Refill tokens based on elapsed time
        let now = Instant::now();
        let elapsed = now.duration_since(self.last_refill).as_secs_f64();
        self.tokens = (self.tokens + elapsed * limit).min(self.bucket_size);
        self.last_refill = now;

        // Wait if not enough tokens
        if self.tokens < bytes as f64 {
            let wait_secs = (bytes as f64 - self.tokens) / limit;
            sleep(Duration::from_secs_f64(wait_secs)).await;
            self.tokens = 0.0;
        } else {
            self.tokens -= bytes as f64;
        }
    }
}

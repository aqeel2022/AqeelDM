//! Adaptive download speed and connection optimizer

pub struct SpeedOptimizer {
    global_limit: Option<u64>,
}

impl SpeedOptimizer {
    pub fn new(global_limit: Option<u64>) -> Self {
        Self { global_limit }
    }

    /// Calculates if throttling sleep is required and returns duration in ms
    pub fn calculate_throttle_delay(&self, downloaded_in_period: u64, period_ms: u64) -> u64 {
        let limit = match self.global_limit {
            Some(l) if l > 0 => l,
            _ => return 0,
        };

        let target_bytes_per_ms = limit as f64 / 1000.0;
        let actual_bytes_per_ms = downloaded_in_period as f64 / period_ms as f64;

        if actual_bytes_per_ms > target_bytes_per_ms {
            let expected_total_time = downloaded_in_period as f64 / target_bytes_per_ms;
            let excess_ms = expected_total_time - period_ms as f64;
            excess_ms.round().max(0.0) as u64
        } else {
            0
        }
    }

    /// Dynamically optimizes connection count based on latency and speed trends
    pub fn optimize_connections(&self, current_connections: usize, speed_trend_up: bool) -> usize {
        if speed_trend_up {
            (current_connections + 1).min(32)
        } else {
            (current_connections - 1).max(1)
        }
    }
}

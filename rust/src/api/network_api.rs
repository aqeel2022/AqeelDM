//! Network monitoring API exposed to Flutter

/// Global network statistics
#[derive(Debug, Clone, Default)]
pub struct GlobalNetworkStats {
    pub download_speed_bps: u64,
    pub upload_speed_bps: u64,
    pub active_connections: u32,
    pub active_downloads: u32,
    pub total_downloaded: u64,
}

/// Get current network statistics
pub async fn get_network_stats() -> GlobalNetworkStats {
    // TODO: Implement with real network monitor
    GlobalNetworkStats::default()
}

pub mod plugin_manager;

/// Core plugin trait
pub trait AeroGetPlugin: Send + Sync {
    fn name(&self) -> &str;
    fn version(&self) -> &str;
    fn description(&self) -> &str;
    fn can_handle(&self, url: &str) -> bool;
    fn extract_download_info(&self, url: &str) -> Result<PluginDownloadInfo, PluginError>;
    fn on_download_start(&self, _task_id: &str) {}
    fn on_download_complete(&self, _task_id: &str) {}
    fn on_download_error(&self, _task_id: &str, _error: &str) {}
}

#[derive(Debug, Clone)]
pub struct PluginDownloadInfo {
    pub url: String,
    pub filename: String,
    pub total_size: Option<u64>,
    pub headers: Vec<(String, String)>,
}

#[derive(Debug, thiserror::Error)]
pub enum PluginError {
    #[error("URL not supported")]
    NotSupported,
    #[error("Extraction failed: {0}")]
    ExtractionFailed(String),
    #[error("Network error: {0}")]
    NetworkError(String),
    #[error("Authentication required")]
    AuthRequired,
}

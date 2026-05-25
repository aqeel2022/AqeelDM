//! Plugin manager — loads and manages plugins

use std::sync::Arc;
use tokio::sync::RwLock;
use super::{AeroGetPlugin, PluginDownloadInfo, PluginError};

/// Plugin manager
pub struct PluginManager {
    plugins: RwLock<Vec<Arc<dyn AeroGetPlugin>>>,
}

impl PluginManager {
    pub fn new() -> Self {
        Self { plugins: RwLock::new(Vec::new()) }
    }

    /// Register a plugin
    pub async fn register(&self, plugin: Arc<dyn AeroGetPlugin>) {
        let mut plugins = self.plugins.write().await;
        tracing::info!("Registered plugin: {} v{}", plugin.name(), plugin.version());
        plugins.push(plugin);
    }

    /// Find a plugin that can handle the given URL
    pub async fn find_handler(&self, url: &str) -> Option<Arc<dyn AeroGetPlugin>> {
        let plugins = self.plugins.read().await;
        plugins.iter().find(|p| p.can_handle(url)).cloned()
    }

    /// Get all registered plugin names
    pub async fn list_plugins(&self) -> Vec<(String, String)> {
        let plugins = self.plugins.read().await;
        plugins.iter().map(|p| (p.name().to_string(), p.version().to_string())).collect()
    }
}

impl Default for PluginManager {
    fn default() -> Self { Self::new() }
}

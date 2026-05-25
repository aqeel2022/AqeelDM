use anyhow::{anyhow, Result};
use url::Url;

/// Validator and sanitizer for download URLs
pub struct UrlValidator;

impl UrlValidator {
    /// Validates and sanitizes a URL, returning the parsed and canonicalized string.
    pub fn validate_and_sanitize(url_str: &str) -> Result<String> {
        let trimmed = url_str.trim();
        if trimmed.is_empty() {
            return Err(anyhow!("URL cannot be empty"));
        }

        // Support magnet links explicitly
        if trimmed.starts_with("magnet:?") {
            return Self::validate_magnet(trimmed);
        }

        let parsed = Url::parse(trimmed)
            .map_err(|e| anyhow!("Failed to parse URL: {}", e))?;

        let scheme = parsed.scheme();
        if scheme != "http" && scheme != "https" && scheme != "ftp" {
            return Err(anyhow!("Unsupported URL protocol scheme: {}", scheme));
        }

        if parsed.host().is_none() {
            return Err(anyhow!("URL is missing a valid host name"));
        }

        Ok(parsed.to_string())
    }

    /// Simple check if a URL is valid
    pub fn is_valid(url_str: &str) -> bool {
        Self::validate_and_sanitize(url_str).is_ok()
    }

    /// Extract file name from URL path, or a default if none is found
    pub fn extract_filename(url_str: &str) -> String {
        if url_str.starts_with("magnet:?") {
            return Self::extract_magnet_name(url_str);
        }

        if let Ok(parsed) = Url::parse(url_str) {
            if let Some(segments) = parsed.path_segments() {
                if let Some(last) = segments.last() {
                    let decoded = percent_encoding::percent_decode_str(last)
                        .decode_utf8_lossy()
                        .to_string();
                    let trimmed = decoded.trim();
                    if !trimmed.is_empty() && trimmed != "/" {
                        return trimmed.to_string();
                    }
                }
            }
        }
        "downloadfile".to_string()
    }

    fn validate_magnet(magnet: &str) -> Result<String> {
        // Basic magnet checks - must contain xt=urn:btih:
        if !magnet.contains("xt=urn:btih:") {
            return Err(anyhow!("Invalid magnet link: missing BitTorrent Info Hash (xt=urn:btih:)"));
        }
        Ok(magnet.to_string())
    }

    fn extract_magnet_name(magnet: &str) -> String {
        if let Ok(parsed) = Url::parse(magnet) {
            for (key, val) in parsed.query_pairs() {
                if key == "dn" {
                    return val.into_owned();
                }
            }
        }
        "torrent_download".to_string()
    }
}

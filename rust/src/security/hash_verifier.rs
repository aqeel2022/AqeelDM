use std::fs::File;
use std::io::{self, Read};
use std::path::Path;
use anyhow::{Context, Result};
use sha2::{Sha256, Digest};
use md5::Md5;
use hex;

/// High-performance file hash calculator and verifier
pub struct HashVerifier;

impl HashVerifier {
    /// Calculate the SHA-256 hash of a file
    pub fn calculate_sha256<P: AsRef<Path>>(file_path: P) -> Result<String> {
        let mut file = File::open(&file_path)
            .with_context(|| format!("Failed to open file for hashing: {:?}", file_path.as_ref()))?;
        
        let mut hasher = Sha256::new();
        let mut buffer = [0; 64 * 1024]; // 64KB chunk size
        
        loop {
            let count = file.read(&mut buffer)
                .with_context(|| "Failed reading file chunk for SHA-256 calculation")?;
            if count == 0 {
                break;
            }
            hasher.update(&buffer[..count]);
        }
        
        Ok(hex::encode(hasher.finalize()))
    }

    /// Calculate the MD5 hash of a file
    pub fn calculate_md5<P: AsRef<Path>>(file_path: P) -> Result<String> {
        let mut file = File::open(&file_path)
            .with_context(|| format!("Failed to open file for hashing: {:?}", file_path.as_ref()))?;
        
        let mut hasher = Md5::new();
        let mut buffer = [0; 64 * 1024]; // 64KB chunk size
        
        loop {
            let count = file.read(&mut buffer)
                .with_context(|| "Failed reading file chunk for MD5 calculation")?;
            if count == 0 {
                break;
            }
            hasher.update(&buffer[..count]);
        }
        
        Ok(hex::encode(hasher.finalize()))
    }

    /// Verify if the SHA-256 of the file matches the expected hex string (case-insensitive)
    pub fn verify_sha256<P: AsRef<Path>>(file_path: P, expected_hex: &str) -> Result<bool> {
        let actual = Self::calculate_sha256(file_path)?;
        Ok(actual.eq_ignore_ascii_case(expected_hex.trim()))
    }

    /// Verify if the MD5 of the file matches the expected hex string (case-insensitive)
    pub fn verify_md5<P: AsRef<Path>>(file_path: P, expected_hex: &str) -> Result<bool> {
        let actual = Self::calculate_md5(file_path)?;
        Ok(actual.eq_ignore_ascii_case(expected_hex.trim()))
    }
}

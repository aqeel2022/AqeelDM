//! Dynamic chunk splitting / segmenter for multi-threaded downloads

#[derive(Debug, Clone, serde::Serialize, serde::Deserialize)]
pub struct Segment {
    pub index: usize,
    pub start: u64,
    pub end: u64,
}

pub struct Segmenter {
    total_size: u64,
    connections: u64,
    chunk_size: u64,
}

impl Segmenter {
    pub fn new(total_size: u64, connections: u64, chunk_size: u64) -> Self {
        Self {
            total_size,
            connections,
            chunk_size,
        }
    }

    /// Computes the download segments based on file size and target connection count
    pub fn compute_segments(&self) -> Vec<Segment> {
        if self.total_size == 0 {
            return vec![Segment {
                index: 0,
                start: 0,
                end: 0,
            }];
        }

        // If the file is smaller than chunk_size, or single connection is requested, run as 1 segment
        let effective_connections = if self.total_size < self.chunk_size || self.connections <= 1 {
            1
        } else {
            // Cap connections so segments are at least chunk_size
            let max_possible = self.total_size / self.chunk_size;
            self.connections.min(max_possible).max(1)
        };

        let mut segments = Vec::new();
        let size_per_segment = self.total_size / effective_connections;
        let mut start = 0u64;

        for i in 0..effective_connections {
            let end = if i == effective_connections - 1 {
                self.total_size - 1
            } else {
                start + size_per_segment - 1
            };

            segments.push(Segment {
                index: i as usize,
                start,
                end,
            });

            start = end + 1;
        }

        segments
    }
}

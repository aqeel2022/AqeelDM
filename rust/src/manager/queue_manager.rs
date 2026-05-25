//! Download queue manager
//!
//! Manages the download queue with priority-based scheduling.
//! Ensures max concurrent downloads limit is respected.

use std::collections::{BinaryHeap, HashMap};
use std::cmp::Ordering;
use tokio::sync::Mutex;

/// A queued download item
#[derive(Debug, Clone, Eq, PartialEq)]
pub struct QueueItem {
    pub id: String,
    pub priority: u8, // 1-10, higher = sooner
    pub added_at: u64, // Unix timestamp
    pub url: String,
    pub filename: String,
}

impl Ord for QueueItem {
    fn cmp(&self, other: &Self) -> Ordering {
        // Higher priority first, then FIFO by timestamp
        other.priority.cmp(&self.priority)
            .then_with(|| self.added_at.cmp(&other.added_at))
    }
}

impl PartialOrd for QueueItem {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        Some(self.cmp(other))
    }
}

/// Queue manager
pub struct QueueManager {
    queue: Mutex<BinaryHeap<QueueItem>>,
    max_concurrent: Mutex<usize>,
    active_count: Mutex<usize>,
}

impl QueueManager {
    pub fn new(max_concurrent: usize) -> Self {
        Self {
            queue: Mutex::new(BinaryHeap::new()),
            max_concurrent: Mutex::new(max_concurrent),
            active_count: Mutex::new(0),
        }
    }

    /// Add an item to the queue
    pub async fn enqueue(&self, item: QueueItem) {
        let mut queue = self.queue.lock().await;
        queue.push(item);
    }

    /// Get the next item to download (returns None if at capacity or queue empty)
    pub async fn next(&self) -> Option<QueueItem> {
        let active = *self.active_count.lock().await;
        let max = *self.max_concurrent.lock().await;
        if active >= max {
            return None;
        }

        let mut queue = self.queue.lock().await;
        let item = queue.pop();
        if item.is_some() {
            *self.active_count.lock().await += 1;
        }
        item
    }

    /// Mark a download as completed (decrements active count)
    pub async fn on_complete(&self) {
        let mut count = self.active_count.lock().await;
        if *count > 0 {
            *count -= 1;
        }
    }

    /// Get queue length
    pub async fn queue_len(&self) -> usize {
        self.queue.lock().await.len()
    }

    /// Get active download count
    pub async fn active_count(&self) -> usize {
        *self.active_count.lock().await
    }

    /// Update max concurrent downloads
    pub async fn set_max_concurrent(&self, max: usize) {
        *self.max_concurrent.lock().await = max;
    }

    /// Remove an item from the queue by ID
    pub async fn remove(&self, id: &str) -> bool {
        let mut queue = self.queue.lock().await;
        let len_before = queue.len();
        let items: Vec<QueueItem> = queue.drain().filter(|i| i.id != id).collect();
        *queue = items.into_iter().collect();
        queue.len() < len_before
    }
}

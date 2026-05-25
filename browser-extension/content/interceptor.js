(function () {
  'use strict';

  // Inject premium CSS styles for the floating button and NeatDM-style progress popup
  const styles = `
    .aeroget-btn-container {
      position: absolute;
      top: 16px;
      right: 56px;
      z-index: 99999;
      font-family: 'Inter', -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
    }
    .aeroget-dl-btn {
      display: flex;
      align-items: center;
      gap: 6px;
      background: linear-gradient(135deg, #10B981, #059669);
      color: white !important;
      border: 1px solid rgba(255,255,255,0.15);
      border-radius: 8px;
      padding: 8px 12px;
      font-size: 13px;
      font-weight: 600;
      cursor: pointer;
      box-shadow: 0 4px 12px rgba(0,0,0,0.3);
      transition: all 0.2s ease;
      backdrop-filter: blur(8px);
    }
    .aeroget-dl-btn:hover {
      transform: translateY(-1px);
      box-shadow: 0 6px 16px rgba(16, 185, 129, 0.4);
      filter: brightness(1.1);
    }
    .aeroget-dl-btn:active {
      transform: translateY(1px);
    }
    .aeroget-dropdown {
      position: absolute;
      top: 100%;
      right: 0;
      margin-top: 6px;
      background: rgba(17, 24, 39, 0.95);
      border: 1px solid rgba(255, 255, 255, 0.1);
      border-radius: 8px;
      box-shadow: 0 10px 25px rgba(0,0,0,0.5);
      width: 240px;
      max-height: 300px;
      overflow-y: auto;
      backdrop-filter: blur(12px);
      display: none;
      flex-direction: column;
      padding: 6px 0;
    }
    .aeroget-dropdown.show {
      display: flex;
    }
    .aeroget-item {
      padding: 8px 12px;
      color: #E5E7EB !important;
      font-size: 12px;
      font-weight: 500;
      cursor: pointer;
      display: flex;
      justify-content: space-between;
      align-items: center;
      transition: background 0.15s ease;
      text-decoration: none !important;
    }
    .aeroget-item:hover {
      background: rgba(255, 255, 255, 0.1);
      color: #10B981 !important;
    }
    .aeroget-spinner {
      width: 12px;
      height: 12px;
      border: 2px solid rgba(255,255,255,0.3);
      border-radius: 50%;
      border-top-color: white;
      animation: spin 0.8s linear infinite;
    }
    @keyframes spin {
      to { transform: rotate(360deg); }
    }

    /* NeatDM Browser-Direct Download Progress Popup Styles */
    .aeroget-popup-overlay {
      position: fixed;
      top: 0;
      left: 0;
      width: 100vw;
      height: 100vh;
      background: rgba(0, 0, 0, 0.65);
      z-index: 2147483647 !important;
      display: flex;
      justify-content: center;
      align-items: center;
      font-family: 'Inter', -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
    }
    .aeroget-popup-window {
      width: 580px;
      background: #111827;
      border: 1px solid rgba(255, 255, 255, 0.1);
      border-radius: 12px;
      box-shadow: 0 20px 50px rgba(0, 0, 0, 0.6);
      display: flex;
      flex-direction: column;
      overflow: hidden;
      color: #F3F4F6;
    }
    .aeroget-popup-header {
      padding: 12px 16px;
      background: #1F2937;
      display: flex;
      justify-content: space-between;
      align-items: center;
    }
    .aeroget-popup-header-title {
      display: flex;
      align-items: center;
      gap: 10px;
      font-weight: 700;
      font-size: 13px;
    }
    .aeroget-header-icon {
      background: #2563EB;
      color: white;
      width: 20px;
      height: 20px;
      border-radius: 50%;
      display: flex;
      justify-content: center;
      align-items: center;
      font-size: 10px;
    }
    .aeroget-popup-close-btn {
      cursor: pointer;
      font-size: 20px;
      color: #9CA3AF;
      transition: color 0.15s ease;
    }
    .aeroget-popup-close-btn:hover {
      color: white;
    }
    .aeroget-popup-tabs {
      display: flex;
      background: #1F2937;
      height: 34px;
    }
    .aeroget-popup-tab {
      padding: 0 16px;
      display: flex;
      align-items: center;
      font-size: 12px;
      cursor: pointer;
      color: #9CA3AF;
      border-bottom: 2.5px solid transparent;
      transition: all 0.15s ease;
    }
    .aeroget-popup-tab:hover {
      color: white;
    }
    .aeroget-popup-tab.active {
      color: #2563EB;
      font-weight: 700;
      border-bottom-color: #2563EB;
    }
    .aeroget-popup-divider {
      height: 1px;
      background: rgba(255,255,255,0.08);
    }
    .aeroget-popup-body {
      padding: 20px;
      max-height: 400px;
      overflow-y: auto;
    }
    .aeroget-popup-url-link {
      display: block;
      color: #3B82F6;
      font-size: 12px;
      text-decoration: underline;
      margin-bottom: 16px;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .aeroget-info-grid {
      display: flex;
      flex-direction: column;
      gap: 8px;
    }
    .aeroget-info-row {
      display: flex;
      font-size: 12px;
    }
    .aeroget-info-label {
      width: 140px;
      color: #9CA3AF;
    }
    .aeroget-info-val {
      font-weight: 600;
      color: #E5E7EB;
    }
    .aeroget-progress-container {
      height: 14px;
      background: #1F2937;
      border-radius: 4px;
      overflow: hidden;
      margin: 20px 0 14px 0;
    }
    .aeroget-progress-bar {
      height: 100%;
      width: 0%;
      background: #10B981;
      transition: width 0.1s ease;
    }
    .aeroget-segments-label {
      font-size: 10px;
      font-weight: 700;
      color: #9CA3AF;
      margin-bottom: 6px;
    }
    .aeroget-segments-bar {
      height: 20px;
      background: rgba(0,0,0,0.2);
      border: 1px solid rgba(255,255,255,0.1);
      border-radius: 4px;
      display: flex;
      overflow: hidden;
    }
    .aeroget-segment-cell {
      flex: 1;
      border-right: 1px solid rgba(255,255,255,0.1);
      background: transparent;
      transition: background 0.1s ease;
    }
    .aeroget-segment-cell:last-child {
      border-right: none;
    }
    .aeroget-segment-cell.filled {
      background: #2563EB;
    }
    .aeroget-segment-cell.active {
      background: rgba(37, 99, 235, 0.5);
      animation: pulse 1s infinite alternate;
    }
    @keyframes pulse {
      from { background: rgba(37, 99, 235, 0.3); }
      to { background: rgba(37, 99, 235, 0.7); }
    }
    .aeroget-popup-actions {
      display: flex;
      justify-content: flex-end;
      gap: 10px;
      margin-top: 20px;
    }
    .aeroget-action-btn {
      padding: 8px 16px;
      border-radius: 6px;
      font-size: 12px;
      font-weight: 600;
      cursor: pointer;
      border: 1px solid rgba(255,255,255,0.1);
      background: #1F2937;
      color: white;
      transition: all 0.15s ease;
    }
    .aeroget-action-btn:hover {
      background: #374151;
    }
    .aeroget-action-btn.danger {
      border-color: rgba(239, 68, 68, 0.5);
      color: #EF4444;
    }
    .aeroget-action-btn.danger:hover {
      background: rgba(239, 68, 68, 0.1);
    }
    .aeroget-action-btn.success {
      background: #10B981;
      border-color: transparent;
    }
    .aeroget-action-btn.success:hover {
      background: #059669;
    }
    .aeroget-action-btn.secondary {
      background: transparent;
      border-color: transparent;
      color: #9CA3AF;
    }
    .aeroget-action-btn.secondary:hover {
      color: white;
    }
    .aeroget-tab-title {
      font-size: 14px;
      font-weight: 700;
      margin-bottom: 12px;
    }
    .aeroget-options-footer {
      font-size: 11px;
      color: #9CA3AF;
      font-style: italic;
      text-align: center;
      margin-top: 40px;
    }
    .aeroget-connections-list {
      display: flex;
      flex-direction: column;
      gap: 8px;
    }
    .aeroget-conn-row {
      display: flex;
      justify-content: space-between;
      font-size: 12px;
    }
    .aeroget-conn-name {
      font-weight: 700;
    }
    .aeroget-conn-status {
      color: #9CA3AF;
    }
    .aeroget-completed-hero {
      text-align: center;
      margin-bottom: 20px;
    }
    .aeroget-completed-icon {
      width: 48px;
      height: 48px;
      border-radius: 50%;
      background: rgba(16, 185, 129, 0.2);
      border: 2px solid #10B981;
      color: #10B981;
      font-size: 24px;
      line-height: 44px;
      display: inline-block;
      margin-bottom: 10px;
    }
    .aeroget-completed-title {
      font-size: 15px;
      font-weight: 700;
    }
    .aeroget-completed-details {
      padding: 12px;
      background: #1F2937;
      border-radius: 8px;
      border: 1px solid rgba(255,255,255,0.08);
      display: flex;
      flex-direction: column;
      gap: 6px;
    }
  `;

  const styleEl = document.createElement('style');
  styleEl.textContent = styles;
  document.head.appendChild(styleEl);

  // Monitor the DOM to inject the floating button on YouTube player
  function checkAndInject() {
    const ytPlayer = document.querySelector('#movie_player') || document.querySelector('.html5-video-player');
    const video = document.querySelector('video');

    if (!video || !ytPlayer) return;
    if (ytPlayer.querySelector('.aeroget-btn-container')) return; // Already injected

    const container = document.createElement('div');
    container.className = 'aeroget-btn-container';

    const btn = document.createElement('button');
    btn.className = 'aeroget-dl-btn';
    btn.innerHTML = `
      <span class="v-icon">⚡</span>
      <span class="v-label">Download Video</span>
    `;

    const dropdown = document.createElement('div');
    dropdown.className = 'aeroget-dropdown';

    container.appendChild(btn);
    container.appendChild(dropdown);
    ytPlayer.appendChild(container);

    let isFetching = false;

    btn.onclick = async (e) => {
      e.stopPropagation();
      
      if (dropdown.classList.contains('show')) {
        dropdown.classList.remove('show');
        return;
      }

      if (isFetching) return;

      dropdown.innerHTML = '<div style="color:#9CA3AF;font-size:11px;padding:10px 12px;text-align:center;">Sniffing qualities...</div>';
      dropdown.classList.add('show');
      isFetching = true;

      // Swap button to spinner
      btn.innerHTML = `
        <span class="aeroget-spinner"></span>
        <span class="v-label">Sniffing...</span>
      `;

      try {
        const response = await new Promise((resolve, reject) => {
          chrome.runtime.sendMessage(
            { type: 'GET_VIDEO_FORMATS', url: window.location.href },
            (res) => {
              if (chrome.runtime.lastError) {
                reject(new Error(chrome.runtime.lastError.message));
              } else {
                resolve(res);
              }
            }
          );
        });

        if (response && response.error) {
          throw new Error(response.error);
        }

        const formats = response?.formats || [];
        if (formats.length > 0) {
          dropdown.innerHTML = formats.map(f => {
            const sizeFormatted = f.filesize 
                ? formatBytes(parseInt(f.filesize)) 
                : '';
            const sizeLabel = sizeFormatted ? ` (~${sizeFormatted})` : '';
            return `
              <div class="aeroget-item" data-format-id="${f.formatId}" data-res="${f.resolution}" data-ext="${f.ext}">
                <span>${f.resolution || 'Unknown'} - ${f.ext.toUpperCase()}</span>
                <span style="color:#9CA3AF;font-size:10px;">${sizeLabel}</span>
              </div>
            `;
          }).join('');

          dropdown.querySelectorAll('.aeroget-item').forEach(item => {
            item.onclick = () => {
              const downloadId = Date.now().toString();
              chrome.runtime.sendMessage({
                type: 'SEND_TO_AEROGET',
                data: {
                  type: 'ADD_DOWNLOAD',
                  id: downloadId,
                  url: window.location.href,
                  filename: document.title || 'video',
                  format_id: item.dataset.formatId,
                  resolution: item.dataset.res,
                  ext: item.dataset.ext
                }
              });

              dropdown.classList.remove('show');
            };
          });
        } else {
          dropdown.innerHTML = `
            <div class="aeroget-item" id="direct-dl">
              <span>Direct Link Download</span>
            </div>
          `;
          dropdown.querySelector('#direct-dl').onclick = () => {
            const downloadId = Date.now().toString();
            chrome.runtime.sendMessage({
              type: 'SEND_TO_AEROGET',
              data: {
                type: 'ADD_DOWNLOAD',
                id: downloadId,
                url: video.src || window.location.href,
                filename: document.title || 'download'
              }
            });

            dropdown.classList.remove('show');
          };
        }
      } catch (err) {
        let errMsg = 'FFI sniffer unavailable';
        if (err.message && err.message.includes('Extension context invalidated')) {
          errMsg = 'Extension updated. Please refresh page!';
        } else if (err.message && err.message.includes('Disconnected')) {
          errMsg = 'AeroGet app is not running!';
        } else if (err.message) {
          errMsg = err.message;
        }
        dropdown.innerHTML = `<div style="color:#EF4444;font-size:11px;padding:10px 12px;text-align:center;">${errMsg}</div>`;
      } finally {
        isFetching = false;
        // Restore button label
        btn.innerHTML = `
          <span class="v-icon">⚡</span>
          <span class="v-label">Download Video</span>
        `;
      }
    };

    // Close dropdown on outside click
    document.addEventListener('click', () => {
      dropdown.classList.remove('show');
    });
  }



  function formatBytes(bytes) {
    if (!bytes || bytes === 0) return '0 B';
    const k = 1024;
    const sizes = ['B', 'KB', 'MB', 'GB', 'TB'];
    const i = Math.floor(Math.log(bytes) / Math.log(k));
    return parseFloat((bytes / Math.pow(k, i)).toFixed(1)) + ' ' + sizes[i];
  }

  // Monitor for dynamic injections
  const observer = new MutationObserver(checkAndInject);
  if (document.body) observer.observe(document.body, { childList: true, subtree: true });
  
  // Initial check
  setTimeout(checkAndInject, 1000);
})();

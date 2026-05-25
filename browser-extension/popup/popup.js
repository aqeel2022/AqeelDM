(async function () {
  const dot = document.getElementById('dot');
  const status = document.getElementById('status');
  const urlInput = document.getElementById('urlInput');
  const addBtn = document.getElementById('addBtn');
  const videoList = document.getElementById('videoList');
  const cnt = document.getElementById('cnt');
  const captureEnabled = document.getElementById('captureEnabled');

  // Check status
  try {
    const r = await chrome.runtime.sendMessage({ type: 'GET_STATUS' });
    if (r?.connected) { dot.classList.add('on'); status.textContent = 'Connected to AeroGet'; }
    else status.textContent = 'AeroGet not running — start the app';
  } catch { status.textContent = 'Unable to connect'; }

  // Load detected videos
  const [tab] = await chrome.tabs.query({ active: true, currentWindow: true });
  if (tab?.id) {
    const r = await chrome.runtime.sendMessage({ type: 'GET_CAPTURED_VIDEOS', tabId: tab.id });
    const videos = r?.videos ?? [];
    cnt.textContent = videos.length;
    if (videos.length > 0) {
      videoList.innerHTML = videos.map(url => `
        <li class="video-item">
          <span class="v-icon">&#127909;</span>
          <span class="v-url" title="${esc(url)}">${esc(fname(url))}</span>
          <button class="v-btn" data-url="${esc(url)}">Download</button>
        </li>`).join('');
      videoList.querySelectorAll('.v-btn').forEach(b => {
        b.onclick = () => {
          chrome.runtime.sendMessage({ type: 'SEND_TO_AEROGET', data: { type: 'ADD_DOWNLOAD', url: b.dataset.url } });
          b.textContent = 'Sent!'; b.style.background = '#10B981'; b.style.color = 'white';
        };
      });
    }
  }

  // Paste from clipboard
  try {
    const clip = await navigator.clipboard.readText();
    if (clip && isUrl(clip)) urlInput.value = clip;
  } catch {}

  // Add button
  addBtn.onclick = async () => {
    const url = urlInput.value.trim();
    if (!url || !isUrl(url)) { urlInput.style.borderColor = '#EF4444'; return; }
    urlInput.style.borderColor = '';
    await chrome.runtime.sendMessage({ type: 'SEND_TO_AEROGET', data: { type: 'ADD_DOWNLOAD', url, referrer: tab?.url } });
    addBtn.textContent = '\u2713 Sent to AeroGet!';
    addBtn.style.background = '#10B981';
    setTimeout(() => window.close(), 1200);
  };

  // Capture toggle
  const s = await chrome.storage.sync.get(['captureDownloads']);
  captureEnabled.checked = s.captureDownloads !== false;
  captureEnabled.onchange = () => chrome.storage.sync.set({ captureDownloads: captureEnabled.checked });

  function isUrl(s) { try { return ['http:','https:','ftp:','magnet:'].includes(new URL(s).protocol); } catch { return false; } }
  function fname(url) { try { return new URL(url).pathname.split('/').pop() || url.slice(0,40); } catch { return url.slice(0,40); } }
  function esc(s) { return s.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;'); }
})();

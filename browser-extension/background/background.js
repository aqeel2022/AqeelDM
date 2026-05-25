/**
 * AeroGet Browser Extension - Background Service Worker
 */

const AEROGET_PORT = 45678;
const VIDEO_EXTS = new Set(['mp4','mkv','avi','mov','webm','m4v','flv','ts']);
const AUDIO_EXTS = new Set(['mp3','flac','aac','wav','ogg','m4a','opus','wma']);
const STREAM_PATTERNS = [/\.m3u8(\?.*)?$/i, /\.mpd(\?.*)?$/i];
const CAPTURE_EXTS = new Set([
  ...VIDEO_EXTS, ...AUDIO_EXTS,
  'zip','rar','7z','tar','gz','bz2',
  'exe','msi','dmg','deb','rpm','iso',
  'pdf','epub','apk'
]);

let ws = null;
let reconnectTimer = null;

chrome.alarms.onAlarm.addListener((alarm) => {
  if (alarm.name === 'reconnectWS') {
    connectWebSocket();
  }
});

// Context menus
chrome.runtime.onInstalled.addListener(() => {
  chrome.contextMenus.create({ id: 'ag-download-link', title: 'Download with AqeelDM', contexts: ['link'] });
  chrome.contextMenus.create({ id: 'ag-download-video', title: 'Download Video with AqeelDM', contexts: ['video','audio'] });
  chrome.contextMenus.create({ id: 'ag-download-page', title: 'Download All Links on Page', contexts: ['page'] });
});

chrome.contextMenus.onClicked.addListener((info, tab) => {
  if (info.menuItemId === 'ag-download-link' && info.linkUrl)
    sendToAeroGet({ type: 'ADD_DOWNLOAD', url: info.linkUrl, referrer: tab?.url });
  if (info.menuItemId === 'ag-download-video' && info.srcUrl)
    sendToAeroGet({ type: 'ADD_DOWNLOAD', url: info.srcUrl, referrer: tab?.url });
  if (info.menuItemId === 'ag-download-page')
    chrome.tabs.sendMessage(tab.id, { type: 'COLLECT_LINKS' });
});

// Intercept downloads
chrome.downloads.onCreated.addListener(async (item) => {
  const ext = getExt(item.url);
  if (CAPTURE_EXTS.has(ext)) {
    chrome.downloads.cancel(item.id);
    chrome.downloads.erase({ id: item.id });
    const s = await chrome.storage.sync.get(['enabled','captureDownloads']);
    if (s.enabled !== false && s.captureDownloads !== false) {
      sendToAeroGet({ type: 'ADD_DOWNLOAD', url: item.url, referrer: item.referrer });
    }
  }
});

// Monitor network for video streams
chrome.webRequest.onCompleted.addListener(
  (details) => {
    const ext = getExt(details.url);
    if (VIDEO_EXTS.has(ext) && details.type === 'media') addVideo(details.tabId, details.url);
    for (const p of STREAM_PATTERNS) if (p.test(details.url)) { addVideo(details.tabId, details.url); break; }
  },
  { urls: ['<all_urls>'] },
  ['responseHeaders']
);

async function addVideo(tabId, url) {
  const data = await chrome.storage.local.get('capturedVideos');
  const videos = data.capturedVideos || {};
  if (!videos[tabId]) videos[tabId] = [];
  if (!videos[tabId].includes(url)) videos[tabId].push(url);
  await chrome.storage.local.set({ capturedVideos: videos });

  const count = videos[tabId].length;
  chrome.action.setBadgeText({ text: String(count), tabId });
  chrome.action.setBadgeBackgroundColor({ color: '#2563EB', tabId });
}

chrome.tabs.onUpdated.addListener(async (tabId, changeInfo) => {
  if (changeInfo.status === 'loading') {
    const data = await chrome.storage.local.get('capturedVideos');
    const videos = data.capturedVideos || {};
    delete videos[tabId];
    await chrome.storage.local.set({ capturedVideos: videos });
    chrome.action.setBadgeText({ text: '', tabId });
  }
});

chrome.runtime.onMessage.addListener((msg, sender, respond) => {
  if (msg.type === 'GET_CAPTURED_VIDEOS') {
    const tabId = sender.tab?.id ?? msg.tabId;
    chrome.storage.local.get('capturedVideos').then(data => {
      respond({ videos: (data.capturedVideos || {})[tabId] || [] });
    });
    return true;
  } else if (msg.type === 'SEND_TO_AEROGET') {
    sendToAeroGet(msg.data);
    respond({ success: true });
  } else if (msg.type === 'GET_STATUS') {
    respond({ connected: ws !== null && ws.readyState === WebSocket.OPEN });
  } else if (msg.type === 'COLLECTED_LINKS') {
    msg.urls?.forEach(url => sendToAeroGet({ type: 'ADD_DOWNLOAD', url }));
  } else if (msg.type === 'GET_VIDEO_FORMATS') {
    fetchFormats(msg.url)
      .then(res => respond(res))
      .catch(err => respond({ error: err.toString(), formats: [] }));
    return true; // Keep channel open for async response
  }
  return true;
});

function connectWebSocket() {
  if (ws && (ws.readyState === WebSocket.OPEN || ws.readyState === WebSocket.CONNECTING)) {
    return;
  }

  console.log('Connecting to AqeelDM WebSocket server...');
  ws = new WebSocket(`ws://127.0.0.1:${AEROGET_PORT}/add`);

  ws.onopen = () => {
    console.log('Successfully connected to AqeelDM WebSocket server.');
    chrome.action.setBadgeText({ text: 'ON' });
    chrome.action.setBadgeBackgroundColor({ color: '#10B981' });
    chrome.alarms.clear('reconnectWS');
  };

  ws.onmessage = (event) => {
    try {
      const data = JSON.parse(event.data);
      // Forward progress or format response updates to all active tabs
      chrome.tabs.query({}, (tabs) => {
        tabs.forEach(tab => {
          chrome.tabs.sendMessage(tab.id, data).catch(() => {});
        });
      });
    } catch (e) {
      console.error('Error handling WebSocket message:', e);
    }
  };

  ws.onclose = () => {
    console.warn('WebSocket connection closed.');
    chrome.action.setBadgeText({ text: 'OFF' });
    chrome.action.setBadgeBackgroundColor({ color: '#EF4444' });
    ws = null;
    chrome.alarms.create('reconnectWS', { delayInMinutes: 0.1 });
  };

  ws.onerror = (err) => {
    console.error('WebSocket error:', err);
    ws.close();
  };
}

// Connect on startup
connectWebSocket();

async function fetchFormats(url) {
  return new Promise((resolve, reject) => {
    if (!ws || ws.readyState !== WebSocket.OPEN) {
      reject(new Error('Disconnected from AqeelDM server'));
      return;
    }

    const timer = setTimeout(() => {
      ws.removeEventListener('message', formatHandler);
      reject(new Error('Sniffing timeout'));
    }, 12000);

    const formatHandler = (event) => {
      try {
        const data = JSON.parse(event.data);
        if (data.type === 'FORMATS_RESPONSE' && data.url === url) {
          clearTimeout(timer);
          ws.removeEventListener('message', formatHandler);
          if (data.error) {
            reject(new Error(data.error));
          } else {
            resolve(data);
          }
        }
      } catch (e) {
        clearTimeout(timer);
        ws.removeEventListener('message', formatHandler);
        reject(e);
      }
    };

    ws.addEventListener('message', formatHandler);
    ws.send(JSON.stringify({ type: 'GET_FORMATS', url: url }));
  });
}

async function sendToAeroGet(data) {
  if (ws && ws.readyState === WebSocket.OPEN) {
    ws.send(JSON.stringify(data));
  } else {
    const p = new URLSearchParams({ url: data.url, ...(data.referrer && { referrer: data.referrer }) });
    chrome.tabs.create({ url: `aeroget://add?${p}`, active: false });
  }
}

function getExt(url) {
  try { const p = new URL(url).pathname; const parts = p.split('.'); return parts.length > 1 ? parts.pop().toLowerCase() : ''; }
  catch { return ''; }
}

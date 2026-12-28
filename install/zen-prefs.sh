#!/bin/bash
set -euo pipefail

zen_dir="${XDG_CONFIG_HOME:-$HOME/.config}/zen"
# Zen keeps using the pre-XDG location on machines that already have it
if [ -d "$HOME/.zen" ]; then
  zen_dir="$HOME/.zen"
fi

# A headless start creates the profile, so the prefs apply from the very first real launch
if [ ! -f "$zen_dir/profiles.ini" ]; then
  zen-browser --headless --screenshot /dev/null about:blank >/dev/null 2>&1
fi

profile=$(awk -F= '/^\[Install/ { found = 1 } found && /^Default=/ { print $2; exit }' "$zen_dir/profiles.ini")

cat >"$zen_dir/$profile/user.js" <<'JS'
user_pref("browser.sessionstore.restore_pinned_tabs_on_demand", true);
user_pref("spellchecker.dictionary", "en-US,nl");
JS

# Install dir: /opt/zen-browser-bin on Arch, /opt/zen on Fedora
pref_dir=$(dirname /opt/zen*/defaults/pref/channel-prefs.js)
sudo tee "$pref_dir/autoconfig.js" >/dev/null <<'CFG'
pref("general.config.filename", "workstation.cfg");
pref("general.config.obscure_value", 0);
pref("general.config.sandbox_enabled", false);
CFG

sudo tee "$pref_dir/../../workstation.cfg" >/dev/null <<'CFG'
// Gecko ignores spellchecker.dictionary on pages that declare a lang, only a per-site choice beats that
const { classes: Cc, interfaces: Ci } = Components;
const documentTypes = [Ci.nsIContentPolicy.TYPE_DOCUMENT, Ci.nsIContentPolicy.TYPE_SUBDOCUMENT];

Cc["@mozilla.org/observer-service;1"].getService(Ci.nsIObserverService).addObserver((subject) => {
  const channel = subject.QueryInterface(Ci.nsIHttpChannel);
  if (!documentTypes.includes(channel.loadInfo.externalContentPolicyType)) return;
  if (channel.QueryInterface(Ci.nsIPrivateBrowsingChannel).isChannelPrivate) return;

  const site = channel.URI.spec;
  const contentPrefs = Cc["@mozilla.org/content-pref/service;1"].getService(Ci.nsIContentPrefService2);
  let chosen = false;
  contentPrefs.getByDomainAndName(site, "spellcheck.lang", null, {
    handleResult() { chosen = true; },
    handleCompletion() { if (!chosen) contentPrefs.set(site, "spellcheck.lang", "en-US,nl,", null); },
    handleError() {},
  });
}, "http-on-modify-request");
CFG

[ "$(../bin/workstation-machine)" = desktop ] || exit 0

sudo tee -a "$pref_dir/../../workstation.cfg" >/dev/null <<'CFG'

// Loads the pinned and essential tabs of every space after startup. Gecko's own restore loads three at a time
// and never waits for the tab in front; this loads one at a time and holds the next while a visible tab is loading.
const { setTimeout, clearTimeout } = ChromeUtils.importESModule("resource://gre/modules/Timer.sys.mjs");
const pollMs = 250;
const maxLoadMs = 15000;
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
const browserWindows = () => [...Services.wm.getEnumerator("navigator:browser")].filter((win) => !win.closed && win.gBrowser);
const isLoading = (tab) => tab.isConnected && tab.hasAttribute("busy");
const isPending = (tab) => tab.isConnected && tab.hasAttribute("pending");

function pendingPinnedTabs() {
  // Synced windows hold copies of the same tab under the same id
  const tabs = new Map();
  for (const win of browserWindows()) {
    for (const tab of win.gZenWorkspaces?.allStoredTabs ?? win.gBrowser.tabs) {
      if (tab.pinned && isPending(tab) && !tab.hasAttribute("zen-empty-tab") && !tabs.has(tab.id || tab)) tabs.set(tab.id || tab, tab);
    }
  }
  return [...tabs.values()];
}

async function waitWhile(condition, maxMs = Infinity) {
  for (let waited = 0; waited < maxMs && condition(); waited += pollMs) await sleep(pollMs);
}

async function loadInBackground(tab) {
  const { gBrowser } = tab.ownerDocument.defaultView;
  if (!tab.linkedBrowser.isConnected) {
    // A reload before the tab has its history back would load about:blank
    const historyRestored = new Promise((resolve) => {
      const timeout = setTimeout(resolve, maxLoadMs);
      tab.addEventListener("SSTabRestoring", () => { clearTimeout(timeout); resolve(); }, { once: true });
    });
    gBrowser.insertBrowser(tab);
    await historyRestored;
  }
  if (!isPending(tab)) return;
  tab.linkedBrowser.reload();
  await waitWhile(() => isPending(tab), maxLoadMs);
  await waitWhile(() => isLoading(tab), maxLoadMs);
}

async function loadPinnedTabs() {
  for (const tab of pendingPinnedTabs()) {
    await waitWhile(() => browserWindows().some((win) => isLoading(win.gBrowser.selectedTab)), maxLoadMs);
    if (!isPending(tab)) continue;
    try {
      await loadInBackground(tab);
    } catch (error) {
      Components.utils.reportError(error);
    }
  }
}

const restored = (subject, topic) => {
  Services.obs.removeObserver(restored, topic);
  loadPinnedTabs().catch(Components.utils.reportError);
};
Services.obs.addObserver(restored, "sessionstore-windows-restored");
CFG

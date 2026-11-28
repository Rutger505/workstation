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

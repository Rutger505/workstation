#!/bin/bash
set -euo pipefail

# Linking sudo-rs while it can't parse sudoers would leave no working sudo at all
if ! sudo visudo-rs -c >/dev/null; then
  echo "sudo-rs can't parse sudoers, not linking it" >&2
  exit 0
fi

# /usr/local/bin shadows /usr/bin, and sudo-rs picks its mode from argv[0]. Fedora's sudo-rs has no sudoedit-rs.
sudo ln -sf /usr/bin/sudo-rs /usr/local/bin/sudo
sudo ln -sf /usr/bin/visudo-rs /usr/local/bin/visudo

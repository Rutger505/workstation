#!/bin/bash
set -euo pipefail

systemctl --user enable workstation-update-self.timer

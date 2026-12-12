#!/bin/bash
set -euo pipefail

systemctl --user enable workstation-update-self.timer workstation-update-self.path workstation-update-listen.service

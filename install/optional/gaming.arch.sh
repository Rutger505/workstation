#!/bin/bash
set -euo pipefail

../bin/workstation-fetch-key "Clip sharing (Super+C)" .config/clips-upload/env "${XDG_CONFIG_HOME:-$HOME/.config}/clips-upload/env"

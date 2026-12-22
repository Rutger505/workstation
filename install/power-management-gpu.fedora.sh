#!/bin/bash
set -euo pipefail

[ "$(../bin/workstation-machine)" = laptop ] || exit 0

install_packages python3-envycontrol

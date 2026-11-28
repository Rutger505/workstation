#!/bin/bash
set -euo pipefail

# Serial devices (microcontrollers)
sudo usermod -aG dialout "$USER"

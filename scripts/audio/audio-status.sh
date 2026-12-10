#!/usr/bin/env bash
set -euo pipefail

# Each pactl call prints one JSON document without a newline; Audio.qml reads one per line.
pactl --format=json info
echo
pactl --format=json list

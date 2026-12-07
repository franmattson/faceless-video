#!/bin/bash
# Rebuild the faceless video pipeline in a fresh cloud container. Idempotent.
set -e
W=/tmp/work; mkdir -p $W /tmp/voices/lt
cp -n "$(dirname "$0")"/*.py $W/ 2>/dev/null || true
python3 -c "import piper" 2>/dev/null || pip install -q piper-tts numpy pillow
[ -f /tmp/voices/lt/en-us-libritts-high.onnx ] || (cd /tmp/voices && curl -sSL -o lt.tgz https://github.com/rhasspy/piper/releases/download/v0.0.2/voice-en-us-libritts-high.tar.gz && tar xzf lt.tgz -C lt)
[ -x /tmp/bvenv/bin/python3 ] || (python3 -m venv /tmp/bvenv && /tmp/bvenv/bin/pip install -q bpy)
echo ready

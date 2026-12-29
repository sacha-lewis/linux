#!/usr/bin/env bash
# Installs: Whisper, which writes down what is said in a video or recording,
#           with timings (command `whisper-cli`), and one speech model.
#           Everything runs on this computer; no audio is sent anywhere.
# How:      Homebrew (whisper.cpp; not in Aurora or on Flathub). The model,
#           large-v3-turbo (574 MB, many languages), comes from whisper.cpp's
#           own page on Hugging Face and is checked against its checksum.
#           Runs `brew update` first: on a fresh machine Homebrew can be too
#           old to install from.
# Check:    `brew list whisper.cpp` succeeds and the model file exists.
#           The model only gets its final name after the checksum passes.
# Sudo:     not needed.
#
# Example (needs a WAV file, 16 kHz):
#   ffmpeg -i video.mp4 -ar 16000 -ac 1 audio.wav
#   whisper-cli -m ~/.local/share/whisper/ggml-large-v3-turbo-q5_0.bin -f audio.wav -osrt
set -euo pipefail

MODEL="ggml-large-v3-turbo-q5_0.bin"
MODEL_SHA256="394221709cd5ad1f40c46e6031ca61bce88931e6e088c188294c6d5a55ffa7e2"
MODEL_URL="https://huggingface.co/ggerganov/whisper.cpp/resolve/main/$MODEL"
MODEL_DIR="$HOME/.local/share/whisper"

have_program() { brew list whisper.cpp >/dev/null 2>&1; }
have_model() { [[ -f "$MODEL_DIR/$MODEL" ]]; }

if have_program && have_model; then
    echo "whisper: already installed"
    exit 0
fi

if ! have_program; then
    echo "whisper: updating Homebrew"
    brew update
    echo "whisper: installing whisper.cpp with Homebrew"
    brew install whisper.cpp
fi

if ! have_model; then
    echo "whisper: downloading the speech model (574 MB)"
    mkdir -p "$MODEL_DIR"
    curl -fL --no-progress-meter -o "$MODEL_DIR/$MODEL.part" "$MODEL_URL"
    if ! echo "$MODEL_SHA256  $MODEL_DIR/$MODEL.part" | sha256sum --check --quiet; then
        rm -f "$MODEL_DIR/$MODEL.part"
        echo "whisper: the model's checksum is wrong; nothing was kept" >&2
        exit 1
    fi
    mv "$MODEL_DIR/$MODEL.part" "$MODEL_DIR/$MODEL"
fi

echo "whisper: installed"

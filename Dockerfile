FROM ghcr.io/nightfall93/runpod-comfyui-minimax-h3:cuda13-ada

ENV DEBIAN_FRONTEND=noninteractive

# 1. Instalar herramientas de descarga rápida en la imagen base
RUN pip install --no-cache-dir --upgrade huggingface_hub hf_transfer

# 2. Preinstalar nodo CodecOPSD (si la URL cambia, el script de arranque lo corrige)
WORKDIR /workspace/runpod-slim/ComfyUI/custom_nodes
RUN git clone https://github.com/CodecOPSD/ComfyUI-CodecOPSD.git || true
RUN if [ -f "ComfyUI-CodecOPSD/requirements.txt" ]; then \
      pip install --no-cache-dir -r ComfyUI-CodecOPSD/requirements.txt; \
    fi

# 3. Incrustar el script de descarga de modelos listo para ejecutar en /workspace
RUN cat << 'EOF' > /usr/local/bin/setup_codeopsd.sh
#!/bin/bash
set -e

COMFY_DIR="/workspace/runpod-slim/ComfyUI"
CUSTOM_NODES="$COMFY_DIR/custom_nodes"
MODELS_DIR="$COMFY_DIR/models"

export HF_HUB_ENABLE_HF_TRANSFER=1

echo "=== Verificando nodo CodecOPSD ==="
mkdir -p "$CUSTOM_NODES" && cd "$CUSTOM_NODES"
if [ ! -d "ComfyUI-CodecOPSD" ]; then
    git clone https://github.com/CodecOPSD/ComfyUI-CodecOPSD.git || echo "Aviso: Revisa la URL del repo de CodecOPSD."
fi
if [ -f "ComfyUI-CodecOPSD/requirements.txt" ]; then
    pip install -q --no-cache-dir -r ComfyUI-CodecOPSD/requirements.txt
fi

echo "=== Descargando pesos de CodecOPSD en /workspace (~55 GB) ==="
mkdir -p "$MODELS_DIR/diffusion_models/CodecOPSD"
python3 - << 'PYEOF'
import os
from huggingface_hub import snapshot_download

snapshot_download(
    repo_id=os.environ.get("CODEOPSD_REPO", "CodecOPSD/CodecOPSD-MiniMax-H3"),
    local_dir="/workspace/runpod-slim/ComfyUI/models/diffusion_models/CodecOPSD",
    token=os.environ.get("HF_TOKEN", None),
    resume_download=True
)
PYEOF

rm -rf ~/.cache/huggingface/hub/*
echo "=== Descarga completa. Reinicia ComfyUI para cargar los modelos ==="
EOF

RUN chmod +x /usr/local/bin/setup_codeopsd.sh

WORKDIR /workspace/runpod-slim/ComfyUI

FROM ghcr.io/nightfall93/runpod-comfyui-minimax-h3:cuda13-ada

ENV DEBIAN_FRONTEND=noninteractive

# 1. Instalar herramientas de descarga rápida en la imagen
RUN pip install --no-cache-dir --upgrade huggingface_hub hf_transfer

# 2. Preinstalar nodo CodecOPSD
WORKDIR /workspace/runpod-slim/ComfyUI/custom_nodes
RUN git clone https://github.com/CodecOPSD/ComfyUI-CodecOPSD.git || true
RUN if [ -f "ComfyUI-CodecOPSD/requirements.txt" ]; then \
      pip install --no-cache-dir -r ComfyUI-CodecOPSD/requirements.txt; \
    fi

# 3. Script de descarga de modelos (con bandera para no repetirlo si reinicias)
RUN cat << 'EOF' > /usr/local/bin/setup_codeopsd.sh
#!/bin/bash
set -e

FLAG_FILE="/workspace/.codeopsd_installed"
if [ -f "$FLAG_FILE" ]; then
    echo "[CodecOPSD] Modelos ya instalados en /workspace. Omitiendo descarga."
    exit 0
fi

# Esperar 10 segundos a que RunPod monte /workspace correctamente
sleep 10

COMFY_DIR="/workspace/runpod-slim/ComfyUI"
CUSTOM_NODES="$COMFY_DIR/custom_nodes"
MODELS_DIR="$COMFY_DIR/models"

export HF_HUB_ENABLE_HF_TRANSFER=1

echo "[CodecOPSD] Verificando nodo en custom_nodes..."
mkdir -p "$CUSTOM_NODES" && cd "$CUSTOM_NODES"
if [ ! -d "ComfyUI-CodecOPSD" ]; then
    git clone https://github.com/CodecOPSD/ComfyUI-CodecOPSD.git || true
fi
if [ -f "ComfyUI-CodecOPSD/requirements.txt" ]; then
    pip install -q --no-cache-dir -r ComfyUI-CodecOPSD/requirements.txt
fi

echo "[CodecOPSD] Iniciando descarga de pesos (~55 GB) en /workspace..."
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
touch "$FLAG_FILE"
echo "[CodecOPSD] Instalación finalizada. Recarga ComfyUI si ya estaba abierto."
EOF

RUN chmod +x /usr/local/bin/setup_codeopsd.sh

# 4. Wrapper de arranque automático que no bloquea ComfyUI ni JupyterLab
RUN cat << 'EOF' > /usr/local/bin/custom_entrypoint.sh
#!/bin/bash
# Ejecutar setup en segundo plano y guardar el progreso en un log visible
/usr/local/bin/setup_codeopsd.sh > /workspace/codeopsd_setup.log 2>&1 &

# Continuar con el arranque original de la imagen de RunPod / Nightfall
if [ -f "/start.sh" ]; then
    exec /start.sh "$@"
elif [ -f "/entrypoint.sh" ]; then
    exec /entrypoint.sh "$@"
else
    exec "$@"
fi
EOF

RUN chmod +x /usr/local/bin/custom_entrypoint.sh

WORKDIR /workspace/runpod-slim/ComfyUI
ENTRYPOINT ["/usr/local/bin/custom_entrypoint.sh"]

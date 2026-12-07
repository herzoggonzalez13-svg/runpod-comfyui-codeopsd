FROM ghcr.io/nightfall93/runpod-comfyui-minimax-h3:cuda13-ada

ENV DEBIAN_FRONTEND=noninteractive

WORKDIR /workspace/runpod-slim/ComfyUI/custom_nodes

RUN git clone https://github.com/CodecOPSD/ComfyUI-CodecOPSD.git || true

RUN if [ -f "ComfyUI-CodecOPSD/requirements.txt" ]; then \
      pip install --no-cache-dir -r ComfyUI-CodecOPSD/requirements.txt; \
    fi

WORKDIR /workspace/runpod-slim/ComfyUI

#!/bin/bash
set -e

ARGS_FILE="/workspace/runpod-slim/comfyui_args.txt"
mkdir -p /workspace/runpod-slim
cat > "$ARGS_FILE" << 'INNER'
# Custom ComfyUI arguments (one per line, # = comment)
--disable-auto-launch --fast fp16_accumulation --enable-triton-backend --use-sage-attention
INNER

echo "[Qwen21-FastBoot] Skipping 75GB LTX/Gemma downloads and custom_node git updates."

# Download only the 4 Qwen Image 2.1 models in parallel via HF Xet (with curl fallback)
(
  export HF_XET_HIGH_PERFORMANCE=1
  MODELS_DIR="/workspace/runpod-slim/ComfyUI/models"
  for i in $(seq 1 60); do
    [ -d "$MODELS_DIR" ] && break
    sleep 1
  done
  mkdir -p "$MODELS_DIR/diffusion_models" "$MODELS_DIR/text_encoders" "$MODELS_DIR/vae"

  download_model() {
    local subdir="$1"
    local filename="$2"
    local repo="Comfy-Org/Qwen-Image-2.1"
    local remote_path="${subdir}/${filename}"
    local dst="${MODELS_DIR}/${remote_path}"
    if [ -s "$dst" ]; then
      echo "[Qwen21-FastBoot] Already present: ${filename}"
      return 0
    fi
    echo "[Qwen21-FastBoot] Downloading ${filename}..."
    local tmp_dir="${MODELS_DIR}/.tmp_${filename}"
    mkdir -p "$tmp_dir"
    if command -v hf >/dev/null 2>&1 && hf download "$repo" "$remote_path" --local-dir "$tmp_dir" >/dev/null 2>&1; then
      mv "${tmp_dir}/${remote_path}" "$dst"
      rm -rf "$tmp_dir"
      echo "[Qwen21-FastBoot] Ready (hf): ${filename}"
      return 0
    fi
    rm -rf "$tmp_dir"
    local url="https://huggingface.co/${repo}/resolve/main/${remote_path}"
    curl -fL --retry 5 --retry-delay 2 -o "${dst}.tmp" "$url" && mv "${dst}.tmp" "$dst"
    echo "[Qwen21-FastBoot] Ready (curl): ${filename}"
  }

  download_model "diffusion_models" "qwen_image_2.1_int8_convrot.safetensors" &
  download_model "text_encoders" "qwen3vl_8b_int8_convrot.safetensors" &
  download_model "text_encoders" "qwen3.5_9b_qwen_image_2.1_pe_i2i.int8_convrot.safetensors" &
  download_model "vae" "qwen_image_2.1_vae_bf16.safetensors" &
  wait
  echo "[Qwen21-FastBoot] All 4 Qwen Image 2.1 models ready!"
) &

exec /start.sh

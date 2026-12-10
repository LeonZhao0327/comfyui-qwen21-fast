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
  mkdir -p "$MODELS_DIR/diffusion_models" "$MODELS_DIR/text_encoders" "$MODELS_DIR/vae" "$MODELS_DIR/loras"

  download_model() {
    local repo="$1"
    local remote_path="$2"
    local subdir="$3"
    local filename="$4"
    local dst="${MODELS_DIR}/${subdir}/${filename}"
    if [ -s "$dst" ]; then
      echo "[Qwen21-FastBoot] Already present: ${filename}"
      return 0
    fi
    echo "[Qwen21-FastBoot] Downloading ${filename} from ${repo}..."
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

  download_model "Comfy-Org/Qwen-Image-2.1" "diffusion_models/qwen_image_2.1_int8_convrot.safetensors" "diffusion_models" "qwen_image_2.1_int8_convrot.safetensors" &
  download_model "chatrlabs/Qwen-Image-2.1-Uncensored-Omni-Quantized" "qwen-image-2.1-step90000-INT8-ConvRot-comfy.safetensors" "diffusion_models" "qwen-image-2.1-step90000-INT8-ConvRot-comfy.safetensors" &
  download_model "chatrlabs/Qwen-Image-2.1-Uncensored-Omni-LoRA-v0.1" "chatrlabs-omni-turbo-8step-fp32.safetensors" "loras" "chatrlabs-omni-turbo-8step-fp32.safetensors" &
  download_model "Comfy-Org/Qwen-Image-2.1" "text_encoders/qwen3vl_8b_int8_convrot.safetensors" "text_encoders" "qwen3vl_8b_int8_convrot.safetensors" &
  download_model "Comfy-Org/Qwen-Image-2.1" "text_encoders/qwen3.5_9b_qwen_image_2.1_pe_i2i.int8_convrot.safetensors" "text_encoders" "qwen3.5_9b_qwen_image_2.1_pe_i2i.int8_convrot.safetensors" &
  download_model "Comfy-Org/Qwen-Image-2.1" "vae/qwen_image_2.1_vae_bf16.safetensors" "vae" "qwen_image_2.1_vae_bf16.safetensors" &
  wait
  echo "[Qwen21-FastBoot] All 6 Qwen Image 2.1 models (Official + Uncensored step90000 + 8-step Turbo LoRA) ready!"
) &

exec /start.sh

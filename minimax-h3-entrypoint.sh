#!/bin/bash
set -e

ARGS_FILE="/workspace/runpod-slim/comfyui_args.txt"
mkdir -p /workspace/runpod-slim
cat > "$ARGS_FILE" << 'INNER'
# Custom ComfyUI arguments (one per line, # = comment)
--disable-auto-launch --fast fp16_accumulation --enable-triton-backend --use-sage-attention
INNER

echo "[MiniMaxH3-FastBoot] Skipping unrelated models and custom_node git updates."

# Download the 5 MiniMax-H3 R2V models in parallel via HF Xet (with curl fallback)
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
      echo "[MiniMaxH3-FastBoot] Already present: ${filename}"
      return 0
    fi
    echo "[MiniMaxH3-FastBoot] Downloading ${filename} from ${repo}..."
    local tmp_dir="${MODELS_DIR}/.tmp_${filename}"
    mkdir -p "$tmp_dir"
    if command -v hf >/dev/null 2>&1 && hf download "$repo" "$remote_path" --local-dir "$tmp_dir" >/dev/null 2>&1; then
      mv "${tmp_dir}/${remote_path}" "$dst"
      rm -rf "$tmp_dir"
      echo "[MiniMaxH3-FastBoot] Ready (hf): ${filename}"
      return 0
    fi
    rm -rf "$tmp_dir"
    local url="https://huggingface.co/${repo}/resolve/main/${remote_path}"
    curl -fL --retry 5 --retry-delay 2 -o "${dst}.tmp" "$url" && mv "${dst}.tmp" "$dst"
    echo "[MiniMaxH3-FastBoot] Ready (curl): ${filename}"
  }

  download_model "Comfy-Org/MiniMax-H3" "diffusion_models/minimax_h3_ref2va_pruned_int8_convrot.safetensors" "diffusion_models" "minimax_h3_ref2va_pruned_int8_convrot.safetensors" &
  download_model "Comfy-Org/MiniMax-H3" "text_encoders/qwen3vl_32b_minimax_h3_nvfp4_awq.safetensors" "text_encoders" "qwen3vl_32b_minimax_h3_nvfp4_awq.safetensors" &
  download_model "Comfy-Org/MiniMax-H3" "vae/minimax_h3_video_vae_int8_convrot.safetensors" "vae" "minimax_h3_video_vae_int8_convrot.safetensors" &
  download_model "Comfy-Org/MiniMax-H3" "vae/minimax_h3_audio_vae_fp32.safetensors" "vae" "minimax_h3_audio_vae_fp32.safetensors" &
  download_model "Comfy-Org/MiniMax-H3" "loras/minimax_h3_ref2v_turbo_4step_v0.1_comfyui_bf16.safetensors" "loras" "minimax_h3_ref2v_turbo_4step_v0.1_comfyui_bf16.safetensors" &
  wait
  echo "[MiniMaxH3-FastBoot] All 5 MiniMax-H3 R2V models ready!"
) &

exec /start.sh

docker run --gpus all \
  --ipc=host -p 8000:8000 \
  -v ~/.cache/huggingface:/root/.cache/huggingface \
  vllm/vllm-openai:qwen4 Qwen/Qwen4-35B-A3B \
  --trust-remote-code \
  --tensor-parallel-size 1 \
  --gpu-memory-utilization 0.7 \
  --max-num-seqs 1 \
  --max-model-len auto \
  --load-format safetensors \
  --safetensors-load-strategy lazy \
  --engram-config '{"disk_offload":true}' \
  --enable-prefix-caching \
  --disable-flashinfer-autotune \
  --kv-cache-dtype fp8 \
  --attention-config.indexer_kv_dtype fp8 \
  --enable-auto-tool-choice \
  --tool-call-parser qwen4 \
  --reasoning-parser qwen4

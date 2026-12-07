docker run --gpus all \
  --ipc=host --ulimit memlock=-1 --ulimit stack=67108864 -p 8000:8000 \
  -v ~/.cache/huggingface:/root/.cache/huggingface \
  vllm/vllm-openai:qwen4-aarch64 RadixArk/Qwen4-35B-A3B-NVFP4 \
  --served-model-name Qwen4-35B-A3B \
  --enable-prompt-tokens-details \
  --gpu-memory-utilization 0.8 \
  --max-num-seqs 16 \
  --trust-remote-code \
  --enable-prefix-caching \
  --tensor-parallel-size 1 \
  --max-model-len auto \
  --disable-flashinfer-autotune \
  --kv-cache-dtype fp8 \
  --attention-config.indexer_kv_dtype fp8 \
  --enable-auto-tool-choice \
  --tool-call-parser qwen4 \
  --reasoning-parser qwen4 \
  --speculative-config '{"method":"mtp","num_speculative_tokens":3,"index_share_for_mtp_iteration":true}' \
  --default-chat-template-kwargs '{"enable_thinking":false}'

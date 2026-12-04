# https://github.com/tonyd2wild/Qwen4-35B-A3B-DGX-Spark/blob/fac1427717662c4a852839ba3767e5df76a923ca/launch/context.sh
docker run --gpus all \
  --ipc=host --ulimit memlock=-1 --ulimit stack=67108864 -p 8000:8000 \
  -v ~/.cache/huggingface:/root/.cache/huggingface \
  -e VLLM_USE_RUST_FRONTEND=1 \
  vllm/vllm-openai:qwen4 Qwen/Qwen4-35B-A3B-FP8 \
  --trust-remote-code \
  --enable-prefix-caching \
  --tensor-parallel-size 1 \
  --max-model-len 262144 \
  --gpu-memory-utilization 0.62 \
  --max-num-seqs 8 \
  --disable-flashinfer-autotune \
  --kv-cache-dtype fp8 \
  --enable-auto-tool-choice \
  --tool-call-parser qwen4 \
  --reasoning-parser qwen4 \
  --speculative-config '{"method":"mtp","num_speculative_tokens":1,"index_share_for_mtp_iteration":true}' \
  --engram-config '{"disk_offload":true}'

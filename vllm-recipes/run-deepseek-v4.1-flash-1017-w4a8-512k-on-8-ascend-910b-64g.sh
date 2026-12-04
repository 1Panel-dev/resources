# https://github.com/flitai-io/gpuworks/blob/fddbc4f54b1054fa5b1622eb01e94eb1b6478608/internal/server/inferencecatalog/seed/catalog/models/deepseek-ai/deepseek-v4.1-flash-1017/model.yaml
# ModelScope snapshot on the host:
# modelscope download --model Eco-Tech/DeepSeek-V4.1-Flash-1017-w4a8 --revision 2701ad74996ab465759ea37e2e7df132709716e9 --local_dir /opt/models/Eco-Tech/DeepSeek-V4.1-Flash-1017-w4a8
docker run --runtime=ascend \
  -p 8000:8000 \
  --ulimit memlock=-1:-1 \
  --mount type=bind,src=/opt/models/Eco-Tech/DeepSeek-V4.1-Flash-1017-w4a8,dst=/models/Eco-Tech/DeepSeek-V4.1-Flash-1017-w4a8,readonly \
  -w /models \
  -e ASCEND_VISIBLE_DEVICES=0,1,2,3,4,5,6,7 \
  -e VLLM_USE_V2_MODEL_RUNNER=0 \
  -e VLLM_PLE_CPU_OFFLOAD=1 \
  -e VLLM_ENGINE_READY_TIMEOUT_S=36000 \
  -e HCCL_BUFFSIZE=1024 \
  -e HCCL_CONNECT_TIMEOUT=1200 \
  -e PYTORCH_NPU_ALLOC_CONF=expandable_segments:True \
  --entrypoint vllm \
  quay.io/ascend/vllm-ascend:v0.30.0 serve Eco-Tech/DeepSeek-V4.1-Flash-1017-w4a8 \
  --trust-remote-code \
  --quantization ascend \
  --tensor-parallel-size 8 \
  --enable-expert-parallel \
  --max-model-len 524288 \
  --max-num-batched-tokens 4096 \
  --max-num-seqs 8 \
  --gpu-memory-utilization 0.92 \
  --enable-prefix-caching \
  --enable-prompt-tokens-details \
  --block-size 128 \
  --safetensors-load-strategy lazy \
  --tokenizer-mode deepseek_v41 \
  --reasoning-parser deepseek_v41 \
  --tool-call-parser deepseek_v41 \
  --enable-auto-tool-choice \
  --compilation-config '{"cudagraph_mode":"FULL_DECODE_ONLY"}' \
  --async-scheduling \
  --engram-config '{"cpu_offload":true}'

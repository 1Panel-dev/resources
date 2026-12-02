# https://github.com/flitai-io/gpuworks/blob/08ebe9a95ab268012d7c1a98a2ddf048049b17b0/internal/server/inferencecatalog/seed/catalog/models/qwen/qwen3.8-flash-next/model.yaml
# ModelScope snapshot on the host:
# modelscope download --model Eco-Tech/Qwen3.8-Flash-Next-w8a8-mtp --revision c76aa96a5e730de35211d1b0b3d05cc3c67efae5 --local_dir /opt/models/Eco-Tech/Qwen3.8-Flash-Next-w8a8-mtp
docker run --runtime=ascend \
  -p 8000:8000 \
  --mount type=bind,src=/opt/models/Eco-Tech/Qwen3.8-Flash-Next-w8a8-mtp,dst=/models/Eco-Tech/Qwen3.8-Flash-Next-w8a8-mtp,readonly \
  -w /models \
  -e ASCEND_VISIBLE_DEVICES=0,1,2,3 \
  -e VLLM_USE_V2_MODEL_RUNNER=1 \
  -e OMP_NUM_THREADS=8 \
  -e HCCL_BUFFSIZE=200 \
  -e PYTORCH_NPU_ALLOC_CONF=expandable_segments:True \
  -e TORCHNPU_PRECOMPILE_THREADS=4 \
  --entrypoint vllm \
  quay.io/ascend/vllm-ascend:v0.32.0rc1 serve Eco-Tech/Qwen3.8-Flash-Next-w8a8-mtp \
  --tensor-parallel-size 4 \
  --trust-remote-code \
  --quantization ascend \
  --enable-expert-parallel \
  --max-model-len 262144 \
  --max-num-seqs 16 \
  --max-num-batched-tokens 8192 \
  --long-prefill-token-threshold 1024 \
  --long-prefill-token-threshold-adaptive \
  --gpu-memory-utilization 0.95 \
  --kv-cache-memory-bytes 21474836480 \
  --mamba-ssm-cache-dtype float32 \
  --enable-prefix-caching \
  --mamba-cache-mode align \
  --block-size 4096 \
  --limit-mm-per-prompt '{"image":32,"video":0}' \
  --mm-processor-kwargs '{"max_pixels":1048576,"min_pixels":786432}' \
  --reasoning-parser qwen3 \
  --enable-auto-tool-choice \
  --tool-call-parser qwen3_xml \
  --engram-config '{"cpu_offload":true,"dp_shared_memory":false}' \
  --compilation-config '{"cudagraph_capture_sizes":[1,2,4,8,16],"cudagraph_mode":"FULL_DECODE_ONLY"}' \
  --additional-config '{"enable_cpu_binding":false,"ascend_compilation_config":{"fuse_norm_quant":false}}' \
  --no-async-scheduling

################################################################################
# Skip the llama.cpp quant-type-selection test on darwin.
#
# The v1.0.0 snapshot for Qwen3.6-27B is stale.  Upstream fixed it after the
# tag in ggml-org/llama.cpp#32845.  Hydra fails this test on aarch64-darwin for
# release-26.11 while Linux passes.  whisper-cpp depends on llama-cpp, so the
# failure blocks it too.  Drop this overlay once nixpkgs 26.11 ships llama-cpp
# 1.1.0 or later.
################################################################################
final: prev: {
  llama-cpp = prev.llama-cpp.overrideAttrs (old: {
    disabledTests =
      (old.disabledTests or [ ])
      ++ final.lib.optionals final.stdenv.hostPlatform.isDarwin [
        "test-quant-type-selection"
      ];
  });
}

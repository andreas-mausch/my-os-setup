{
  "qwen3.8-flash-next" = {
    directory = "text-generation/Qwen3.8-Flash-Next";
    descriptor = {
      id = "Qwen3.8 Flash Next";
      group = "text";
      ttl = 300;
      type = "llm";
      model = "UD-Q4_K_XL/Qwen3.8-Flash-Next-UD-Q4_K_XL-00001-of-00004.gguf";
      draft = "Qwen3.8-Flash-Next-DFlash2-Q4_K_M.gguf";
      mmproj = "mmproj-BF16.gguf";
      sessions = 2;
      context = 262144;
      think = true;
      preserveThinking = true;
      reasoningEffort = "low";
    };
  };
  qwen4-35b-a3b = {
    directory = "text-generation/Qwen4-35B-A3B";
    descriptor = {
      id = "Qwen4-35B-A3B";
      group = "text";
      preload = true;
      type = "llm";
      model = "UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf";
      draft = "Qwen4-35B-A3B-DFlash2-Q4_K_M.gguf";
      mmproj = "mmproj-BF16.gguf";
      sessions = 2;
      context = 262144;
    };
  };
  "qwen-image-2.1-turbo" = {
    directory = "image-generation/Qwen-Image-2.1-Turbo";
    descriptor = {
      id = "Qwen-Image-2.1-Turbo";
      type = "image";
      group = "image";
      ttl = 120;
      model = ".";
    };
  };
  lustify-krea2-v10-turbo = {
    directory = "image-generation/Lustify-Krea2-V10-Turbo";
    descriptor.backend = "sdcpp";
  };
  hyperflow-h3-flash = {
    directory = "video-generation/HyperFlow-H3-Flash";
    descriptor.backend = "sdcpp";
  };
  faster-whisper-small = {
    directory = "speech-to-text/faster-whisper-small";
    huggingFaceCache = true;
    descriptor = {
      id = "Systran/faster-whisper-small";
      backend = "speaches";
    };
  };
  # Base clones a voice from a reference recording; no built-in voice presets
  # exist. The reference lives in the server-level voice_dir on the target,
  # never in this repository or the Nix store.
  "qwen3-tts-1.7b-base" = {
    directory = "text-to-speech/Qwen3-TTS-12Hz-1.7B-Base";
    descriptor.backend = "tts";
    audio = {
      family = "qwen3_tts";
      task = "tts";
      mode = "streaming";
    };
  };
}

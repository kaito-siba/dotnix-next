{
  inputs,
  lib,
  config,
  ...
}:
let
  allowedUnfree = config.nixpkgs.allowedUnfreePackages;

  # cudaSupport = true の llama-cpp は公開 binary cache に存在しない
  # (cache.nixos.org は unfree な CUDA redist をビルドせず、
  # cuda-maintainers.cachix.org は現在アクセス不可) ので必ずローカルビルドに
  # なる。nixpkgs の既定では 7.5〜12.1 の 9 アーキテクチャ分 ggml-cuda を
  # コンパイルするため、ホストの GPU の compute capability だけに絞る。
  llama-cpp =
    system: capabilities:
    (import inputs.nixpkgs-llama {
      inherit system;
      config = {
        allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) allowedUnfree;
        cudaCapabilities = capabilities;
      };
    }).llama-cpp.override
      { cudaSupport = true; };
in
{
  # Local LLM inference with CUDA offload; chat templates for the models in
  # use live under ./config.
  flake.modules.homeManager.llama =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    let
      package = llama-cpp pkgs.stdenv.hostPlatform.system config.llama.cudaCapabilities;
      museGlimmer = "unsloth/Muse-Glimmer-1.5-30B-GGUF";
    in
    {
      options.llama.cudaCapabilities = lib.mkOption {
        type = lib.types.nonEmptyListOf lib.types.str;
        example = [ "12.0" ];
        description = ''
          ビルド対象にする GPU の compute capability。CUDA ツールキットの
          バージョンではない点に注意 (RTX 4090 = 8.9, RTX 5090 = 12.0)。
          既定値を置かずホスト側での明示を必須にしている。
        '';
      };

      options.llama.server.enable = lib.mkEnableOption ''
        Muse Glimmer 1.5 を DFlash 付きの llama-server で常駐させる user service。
        http://127.0.0.1:8033 で OpenAI 互換の API を出す。model を載せている間は
        VRAM を約 19GiB 使う
      '';

      config = {
        home.packages = [ package ];

        xdg.configFile."llama" = {
          source = ./config;
          recursive = true;
        };

        systemd.user.services.llama-server = lib.mkIf config.llama.server.enable {
          Unit.Description = "llama-server (Muse Glimmer 1.5 + DFlash)";
          Service = {
            ExecStart = lib.concatStringsSep " " [
              (lib.getExe' package "llama-server")
              "-hf ${museGlimmer}:UD-Q4_K_XL"
              # この repo に Q4_K_M の本体は無く、tag は DFlash-2 の drafter (dflash-*-Q4_K_M.gguf) に当たる
              "-hfd ${museGlimmer}:Q4_K_M"
              # HF cache だけを見る。model は先に `llama download -hf unsloth/Muse-Glimmer-1.5-30B-GGUF:UD-Q4_K_XL --no-mmproj --dflash` で取っておく。上げる時も同じ command を手で実行する
              "--offline"
              # 画像入力と DFlash の併用は、draft の受理率が崩れる報告がある (ggml-org/llama.cpp#27342)
              "--no-mmproj"
              "--spec-type draft-dflash2"
              # 既定は 3。上限は drafter の block size (16) - 1
              "--spec-draft-n-max 15"
              # 既定の greedy は temperature 0 向け。この model の sampling の既定は temperature 1.0
              "--spec-draft-sampling probabilistic"
              "-c 131072"
              # context を 1 つの会話で使い切れるよう、slot は 1 つにする
              "-np 1"
              # 既定の auto は空き VRAM から載せる layer 数を決めるが、drafter の分を見積もれない
              "-ngl 99"
              "-fa on"
              "--alias muse-glimmer-1.5"
              # sleep すると KV cache も解放する。復帰後の最初の request は、model と prompt を読み直す
              "--sleep-idle-seconds 600"
              "--host 127.0.0.1"
              "--port 8033"
            ];
            Restart = "on-failure";
            RestartSec = 5;
          };
          Install.WantedBy = [ "default.target" ];
        };
      };
    };
}

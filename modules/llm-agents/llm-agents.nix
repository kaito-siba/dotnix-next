{
  # llm-agents (flake.nix) のパッケージは numtide の CI が build して置く。
  # claude-code / codex はほぼ全 host で使うので base に入れる。
  flake.modules =
    let
      nix.settings = {
        substituters = [ "https://cache.numtide.com" ];
        trusted-public-keys = [
          "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
        ];
      };
    in
    {
      nixos.base = { inherit nix; };
      darwin.base = { inherit nix; };
    };
}

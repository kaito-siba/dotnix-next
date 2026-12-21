{
  description = "brand-new nix configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    # llama-cpp は cudaSupport = true でビルドするため binary cache が一切効かず
    # (cache.nixos.org は unfree な CUDA redist をビルドしない)、nixpkgs-unstable
    # を追うと更新のたびに ggml-cuda の全コンパイルが走る。llama 用だけ rev を
    # 固定し、上げたいときに手で書き換える。
    nixpkgs-llama.url = "github:NixOS/nixpkgs/a349d4b3ce421fa2a68b233bf13609665ebf0884";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/nix-darwin-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    import-tree.url = "github:vic/import-tree";

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    herdr = {
      url = "github:ogulcancelik/herdr";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # v5 (C++ native rewrite). Deliberately does NOT follow our nixpkgs:
    # overriding inputs changes the derivation hash and loses the
    # noctalia.cachix.org binary cache.
    noctalia.url = "github:noctalia-dev/noctalia";

    xremap = {
      url = "github:xremap/nix-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sqlit = {
      url = "github:Maxteabag/sqlit";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Thermalright の LCD/LED コントロールセンター。リリースタグ v9.9.5 より後に
    # NixOS 向けの udev ルール修正が入っているため default ブランチを追う。
    trcc-linux = {
      url = "github:Lexonight1/thermalright-trcc-linux";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # キーボードでマウス操作するツール。flake を持たないのでソースだけ取り込み、
    # modules/fievel でビルドする。`nix flake update fievel` で追従する。
    fievel = {
      url = "github:MontyTheSoftwareEngineer/fievel";
      flake = false;
    };

    # macOS の launcher。darwin 向けは署名済み bundle の fetchurl で、ソース
    # ビルドはできない (Xcode が要る)。release tag の commit には flake.nix が
    # 無いので main の commit で固定し、上げる
    # ときは upstream の release から 7 日以上空ける。look.cachix の鍵は darwin
    # では何もビルドしないので追加しない。
    look = {
      url = "github:kunkka19xx/look/1e7318089b0f2b6ad1ec373114cda61948daf79c";
      inputs.nixpkgs.follows = "nixpkgs";
    };

  };

  outputs =
    { import-tree, flake-parts, ... }@inputs:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ (import-tree ./modules) ];

      systems = [
        "x86_64-linux"
        "aarch64-darwin"
      ];
    };
}

{
  flake.modules.homeManager.dev =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        go
        gopls
        gofumpt
        gotools # goimports
        delve
        golangci-lint # nvim-lint (LazyVim lang.go)
      ];
    };
}

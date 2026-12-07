{
  # GitHub App の Device Flow で 8 時間だけ効く user access token を出す。
  # token は keyring (gnome-keyring の Secret Service) に置かれる。
  # ~/.config/ghtkn/ghtkn.yaml は GitHub App の client_id が要るので、
  # `ghtkn init` で作って手で書く。
  flake.modules.homeManager.ghtkn =
    { pkgs, ... }:
    {
      home.packages = [ pkgs.ghtkn ];
    };
}

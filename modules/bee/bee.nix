{
  # bee: Backlog の CLI (nulab/bee)
  flake.modules.homeManager.bee =
    { pkgs, ... }:
    {
      home.packages = [ (pkgs.callPackage ./_package.nix { }) ];
    };
}

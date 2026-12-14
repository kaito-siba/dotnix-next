{ config, ... }:
let
  hm = config.flake.modules.homeManager;
in
{
  flake.modules.nixos."hosts/sanguinea" = {
    imports =
      with config.flake.modules.nixos;
      [
        base
        shell
        openssh
        virtualisation
        tailscale
        noctalia
        sbx

        # Desktop session
        desktop
        bluetooth
        fonts
        printing
        xremap
        fievel

        # Compatibility for non-nix binaries (incl. mason-installed LSPs)
        compat

        # Storage
        nas

        # Entertainment
        gaming

        # Users
        w963n

        # QDevice
        qnetd
      ]
      ++ [
        {
          home-manager.users.w963n.imports = [
            hm.base
            hm.shell
            hm.cli-tools
            hm.neovim
            hm.obsidian
            hm.claude-code
            hm.ai
            hm.sbx

            # hm.calendar is deliberately absent: modules/calendar/secrets is
            # not encrypted for this host's w963n age key yet, so the
            # user-level sops-nix activation would fail. Re-add it once the key
            # is listed in .sops.yaml and calendar.yaml has been re-encrypted.

            # Terminal
            hm.ghostty

            # Desktop session
            hm."desktop/linux"
            hm.noctalia
            hm.fievel

            # Desktop applications
            hm.chromium
            hm.slack
            hm.vesktop
            hm.onlyoffice
            hm.smoothcsv
            hm.video-player

            # Tracking
            hm.activitywatch

            # Development
            hm.dev
            hm.herdr-app
            hm.ghtkn
          ];
        }
      ];
  };
}

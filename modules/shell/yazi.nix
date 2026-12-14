{
  flake.modules.homeManager.shell =
    { config, pkgs, ... }:
    let
      yazi-plugins = pkgs.fetchFromGitHub {
        owner = "yazi-rs";
        repo = "plugins";
        rev = "97fc4fe162280bbb9bc0d9d77c3c46a1f2518036";
        hash = "sha256-yOdK1DM7SQEhtF4sjVZUxrsftvcNS5dD23dC90zb5y4=";
      };
      yazi-flavors = pkgs.fetchFromGitHub {
        owner = "yazi-rs";
        repo = "flavors";
        rev = "be0b21d0873092a63946cc2678dd700aac945902";
        hash = "sha256-Dy73TfcrcbCXY9lwDszNgAKLiCAHf1KIwC4Q5U6k21E=";
      };
    in
    {
      programs.yazi = {
        enable = true;

        # nixpkgs' yazi is a wrapper that already puts every optional dep on
        # yazi's PATH (jq, poppler-utils, 7zz, ffmpeg, fd, ripgrep, fzf,
        # zoxide, imagemagick, chafa, resvg, file); extraPackages adds the
        # ones it doesn't ship.
        package = pkgs.yazi.override {
          extraPackages = with pkgs; [
            exiftool
            mediainfo
          ];
        };
        enableZshIntegration = true;
        shellWrapperName = "y";

        settings = {
          mgr = {
            show_hidden = true;
          };
          preview = {
            max_width = 1000;
            max_height = 1000;
          };
        };

        plugins = {
          chmod = "${yazi-plugins}/chmod.yazi";
        };

        # Follows the terminal's light/dark background, matching the
        # ghostty/noctalia auto light-dark switching.
        flavors = {
          catppuccin-latte = "${yazi-flavors}/catppuccin-latte.yazi";
          catppuccin-mocha = "${yazi-flavors}/catppuccin-mocha.yazi";
        };

        theme = {
          flavor = {
            light = "catppuccin-latte";
            dark = "catppuccin-mocha";
          };
        };

        keymap = {
          mgr.prepend_keymap = [
            {
              on = [
                "c"
                "m"
              ];
              run = "plugin chmod";
              desc = "Chmod on selected files";
            }
          ];
        };
      };
    };
}

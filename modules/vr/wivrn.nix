{
  # Meta Quest を WiVRn (OpenXR streaming) で繋いで Steam の VR game を遊ぶ。
  # Virtual Desktop / Quest Link の PC 側は Linux に無いため。
  # server は常駐させず、使うときに wivrn-dashboard から起動する。
  flake.modules.nixos.vr =
    { pkgs, ... }:
    {
      services.wivrn = {
        enable = true;
        openFirewall = true;
        # NVENC は cudaSupport を立てた build にしか入らない
        package = pkgs.wivrn.override { cudaSupport = true; };
        # Proton の container から WiVRn の runtime を見えるようにする
        steam.importOXRRuntimes = true;
      };

      # VRChat のワールド内の動画 player (RTSP / HLS) 用
      programs.steam.extraCompatPackages = [ pkgs.proton-rtsp-bin ];
    };
}

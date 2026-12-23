{
  # Meta Quest を WiVRn (OpenXR streaming) で繋いで Steam の VR game を遊ぶ。
  # Virtual Desktop / Quest Link の PC 側は Linux に無いため。
  # server は常駐させず、使うときに wivrn-dashboard から起動する。
  # encoder は既定の Vulkan Video を使う。NVENC (cudaSupport) はフレームが欠けるたびに
  # IDR を待って送信が止まり、VRChat で Vulkan より体感が悪かった。
  flake.modules.nixos.vr =
    { pkgs, ... }:
    {
      services.wivrn = {
        enable = true;
        openFirewall = true;
        # Proton の container から WiVRn の runtime を見えるようにする
        steam.importOXRRuntimes = true;
      };

      # VRChat のワールド内の動画 player (RTSP / HLS) 用
      programs.steam.extraCompatPackages = [ pkgs.proton-rtsp-bin ];
    };
}

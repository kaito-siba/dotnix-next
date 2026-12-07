{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "sbx";
  # nixpkgs 未収録のバイナリなので手動 bump (version と hash を書き換える)。
  version = "0.55.0";

  src = fetchurl {
    url = "https://github.com/docker/sbx-releases/releases/download/v${finalAttrs.version}/DockerSandboxes-linux-amd64.tar.gz";
    hash = "sha256-grpQDg2hwTm87wd/FqMYQOBLGaDinjLeULD8jlX87AQ=";
  };

  sourceRoot = "docker-sbx";

  # sbx 本体は静的リンク。docklet / GPU shim / mkfs.* は glibc 向けなので patch する。
  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [ stdenv.cc.cc.lib ];

  # sbx は自身の隣の ../libexec から helper を探すので、install.sh と同じ配置にする。
  # GPU shim は suid を付けないと使えない (`sudo <shim> install`) ので同梱だけしておく。
  # x86_64 の kernel は docklet に埋め込まれている。libexec に kernel を置くと埋め込みより優先されるので置かない。
  installPhase = ''
    runHook preInstall

    install -Dm755 sbx $out/bin/sbx

    for f in docker-docklet containerd-shim-nerdbox-gpu-v1 mkfs.erofs mkfs.ext4; do
      install -Dm755 $f $out/libexec/$f
    done
    install -m644 sailor-rootfs-*.erofs $out/libexec/

    runHook postInstall
  '';

  dontStrip = true;

  meta = {
    description = "Run AI coding agents in isolated microVM sandboxes";
    homepage = "https://docs.docker.com/ai/sandboxes/";
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "sbx";
  };
})

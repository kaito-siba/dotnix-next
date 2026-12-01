{
  lib,
  stdenv,
  fetchurl,
  wrapGAppsHook3,
  autoPatchelfHook,
  patchelfUnstable,
  alsa-lib,
  curl,
  dbus-glib,
  gtk3,
  libxtst,
  libva,
  pciutils,
  pipewire,
  adwaita-icon-theme,
  writeText,
}:
let
  # upstream の release tarball (Firefox のバイナリと同じ作り)。上げるときは
  # release から 7 日以上空け、version と hash を一緒に書き換える。hash は
  # release の SHA256SUMS の値を SRI にしたもの。
  version = "0.1.22";

  libName = "vimma-bin-${version}";

  # Mozilla の updater を止める。Vimma 自前の updater は wrapper の lockPref で
  # 止め、wrapFirefox が置く is-packaged-app で tarball 扱いされなくなる。
  policies = writeText "vimma-policies.json" (
    builtins.toJSON {
      policies.DisableAppUpdate = true;
    }
  );
in
stdenv.mkDerivation {
  pname = "vimma-bin-unwrapped";
  inherit version;

  src = fetchurl {
    url = "https://github.com/vimma-browser/vimma/releases/download/v${version}/vimma-${version}-linux-x86_64.tar.xz";
    hash = "sha256-a+IFefIrMDmP1mkqzT8eOwLzP7PtURMl0fl0vM/53BI=";
  };

  nativeBuildInputs = [
    wrapGAppsHook3
    autoPatchelfHook
    patchelfUnstable
  ];
  buildInputs = [
    gtk3
    adwaita-icon-theme
    alsa-lib
    dbus-glib
    libxtst
  ];
  runtimeDependencies = [
    curl
    pciutils
    libva.out
  ];
  appendRunpaths = [ "${pipewire}/lib" ];
  # Firefox の relrhack が固定 offset から relocation を読むため。
  patchelfFlags = [ "--no-clobber-old-sections" ];

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/lib/${libName}"
    cp -r * "$out/lib/${libName}"

    mkdir -p "$out/lib/${libName}/distribution"
    ln -s ${policies} "$out/lib/${libName}/distribution/policies.json"

    mkdir -p "$out/bin"
    ln -s "$out/lib/${libName}/vimma" "$out/bin/vimma"

    runHook postInstall
  '';

  # vimma-ctl は static-pie で、patchelf を通すと起動時に segfault する
  # (RPATH の shrink も autoPatchelf も書き換える)。どちらも自動では走らせず、
  # vimma-ctl を外した状態で autoPatchelf を呼ぶ。bin/vimma-ctl は
  # wrapGAppsHook に包ませないよう、fixup の最後に置く。
  dontPatchELF = true;
  dontAutoPatchelf = true;
  postFixup = ''
    mv "$out/lib/${libName}/vimma-ctl" "$TMPDIR/vimma-ctl"
    autoPatchelf "$out"
    mv "$TMPDIR/vimma-ctl" "$out/lib/${libName}/vimma-ctl"
    ln -s "$out/lib/${libName}/vimma-ctl" "$out/bin/vimma-ctl"
  '';

  passthru = {
    applicationName = "Vimma";
    binaryName = "vimma";
    inherit libName;
    ffmpegSupport = true;
    gssSupport = true;
    inherit gtk3;
  };

  meta = {
    description = "Keyboard-first browser built on Firefox (binary package)";
    homepage = "https://github.com/vimma-browser/vimma";
    license = lib.licenses.mpl20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "vimma";
  };
}

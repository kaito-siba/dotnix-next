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

  # 自前の updater は store を書き換えられないので止める。nix で入れたことを
  # is-packaged-app で示し、about:vimma に「tarball を上から展開しろ」と
  # 案内させない。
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

    echo "vimma-package=nix" > "$out/lib/${libName}/is-packaged-app"

    mkdir -p "$out/lib/${libName}/distribution"
    ln -s ${policies} "$out/lib/${libName}/distribution/policies.json"

    mkdir -p "$out/bin"
    ln -s "$out/lib/${libName}/vimma" "$out/bin/vimma"
    # vimma-ctl は static-pie なので patchelf も wrapper も要らない。
    ln -s "$out/lib/${libName}/vimma-ctl" "$out/bin/vimma-ctl"

    runHook postInstall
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

{
  lib,
  buildNpmPackage,
  fetchurl,
  jq,
}:
buildNpmPackage (finalAttrs: {
  pname = "bee";
  # nixpkgs 未収録で、upstream は npm にしか置かないので手動 bump。npm の公開から 7 日空け、version と hash を書き換えて package-lock.json と npmDepsHash も作り直す
  version = "1.2.1";

  # dist/ は build 済み。hash は registry の dist.integrity
  src = fetchurl {
    url = "https://registry.npmjs.org/@nulab/bee/-/bee-${finalAttrs.version}.tgz";
    hash = "sha512-nZVq99pIEb0xRLbPItTOLfuTe2mVQuLHjsXBjbLGihw0JKWkdz+SjZ4/fPNoNmcDESjq6CxT8aGl0+GfPAzPjw==";
  };

  # tarball に lock が無いので自前の lock を置く。lock は devDependencies を消した package.json から `npm install --package-lock-only --ignore-scripts --before=<7 日前>` で作り、依存も 7 日冷やす。devDependencies は npm に無い workspace の @repo/* を指すので消す
  postPatch = ''
    ${lib.getExe jq} 'del(.devDependencies)' package.json > package.json.tmp
    mv package.json.tmp package.json
    cp ${./package-lock.json} package-lock.json
  '';

  npmDepsHash = "sha256-W8owBF3hNi/Zhg4wPAo/4qDO9hQtwT8U7LoQKALecyU=";
  dontNpmBuild = true;

  meta = {
    description = "Command-line tool to view and manage Backlog";
    homepage = "https://github.com/nulab/bee";
    license = lib.licenses.mit;
    mainProgram = "bee";
  };
})

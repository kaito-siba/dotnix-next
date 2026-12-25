{
  # Slack の依頼と commitment (自分への約束) はこの常駐機の aw-secretary が集めて
  # 持つ。API (aw-secretary serve) は nix で管理していない: aw-secretary の repo にある
  # deploy/systemd/aw-secretary-serve.service を、user が手で ~/.config/systemd/user
  # に置いて有効にする。この host は tailnet に繋がないので、他の machine からは読めない。
  flake.modules.nixos."hosts/albiflora" = {
    # aw-secretary serve の既定の port。config.toml の [commitments.api] port と揃える
    home-manager.users.w963n.herdr-app.commitmentsUrl = "http://127.0.0.1:8793";

    # aw-secretary の serve と timer は user の unit なので、logout している間も動かす
    users.users.w963n.linger = true;
  };
}

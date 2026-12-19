{ pkgs, ... }:
let
  # gsm's Enshrouded server (instance myworld), reached directly instead of through playit;
  # must match queryPort in that instance's config/enshrouded_server.json
  enshroudedPort = 15637;
  port = toString enshroudedPort;
  # The router may grant a different public port than requested and natpmpc still exits 0
  natpmpForward = pkgs.writeShellScript "natpmp-enshrouded" ''
    out=$(${pkgs.libnatpmp}/bin/natpmpc -a ${port} ${port} udp 3600)
    echo "$out"
    grep -q "Mapped public port ${port} protocol UDP to local port ${port}" <<<"$out"
  '';
in
{
  features = {
    grub.enable = true;
    nh.enable = true;
    docs.enable = true;
    fcitx.enable = true;
  };

  networking.firewall.allowedUDPPorts = [ enshroudedPort ];

  # The router's admin login is unavailable but it accepts NAT-PMP, whose mappings
  # expire after their lifetime and on router reboot, so renew one every 5 minutes
  systemd.services.natpmp-enshrouded = {
    description = "Forward public UDP ${port} to this host through NAT-PMP";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    serviceConfig = {
      Type = "oneshot";
      DynamicUser = true;
      # natpmpc retries for about two minutes when the router does not answer
      TimeoutStartSec = "3min";
      ExecStart = natpmpForward;
    };
  };

  systemd.timers.natpmp-enshrouded = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "1min";
      OnUnitActiveSec = "5min";
    };
  };
}

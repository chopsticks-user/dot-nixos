{ pkgs, ... }:
let
  # gsm's Enshrouded server (instance myworld), reached directly instead of through playit
  enshroudedPort = 15637;
  port = toString enshroudedPort;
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
  # expire after their lifetime and on router reboot, so renew one every 30 minutes
  systemd.services.natpmp-enshrouded = {
    description = "Forward public UDP ${port} to this host through NAT-PMP";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    serviceConfig = {
      Type = "oneshot";
      DynamicUser = true;
      # natpmpc retries for about two minutes when the router does not answer
      TimeoutStartSec = "3min";
      ExecStart = "${pkgs.libnatpmp}/bin/natpmpc -a ${port} ${port} udp 3600";
    };
  };

  systemd.timers.natpmp-enshrouded = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "1min";
      OnUnitActiveSec = "30min";
    };
  };
}

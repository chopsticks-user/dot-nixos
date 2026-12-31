{
  lib,
  pkgs,
  constants,
  ...
}:
let
  seanimePort = 43211;

  # gsm's Satisfactory server: the instance's port (UDP and TCP) and, always 1111 above it,
  # the reliable messaging port (TCP); must match `port` in that instance's instance.toml
  satisfactoryPort = 7777;
  satisfactoryReliablePort = satisfactoryPort + 1111;
  # gsm's Enshrouded server; must match `port` in that instance's instance.toml
  enshroudedPort = 15637;

  # NAT-PMP mappings expire after their lifetime and on router reboot, so a timer renews
  # them every 5 minutes. Only one host at a time can hold a public port.
  natpmpService = name: forwards: {
    description = "Forward the public ${name} ports to this host through NAT-PMP";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    serviceConfig = {
      Type = "oneshot";
      DynamicUser = true;
      # natpmpc retries for about two minutes when the router does not answer
      TimeoutStartSec = "3min";
      # The router may grant a different public port than requested and natpmpc still exits 0
      ExecStart = pkgs.writeShellScript "natpmp-${name}" ''
        forward() {
          out=$(${pkgs.libnatpmp}/bin/natpmpc -a "$1" "$1" "$2" 3600)
          echo "$out"
          grep -q "Mapped public port $1 protocol ''${2^^} to local port $1 " <<<"$out" || exit 1
        }
        ${lib.concatMapStringsSep "\n" (f: "forward ${toString f.port} ${f.protocol}") forwards}
      '';
    };
  };
  natpmpTimer = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "1min";
      OnUnitActiveSec = "5min";
    };
  };
in
{
  features = {
    grub.enable = true;
    nh.enable = true;
    docs.enable = true;
    fcitx.enable = true;
    core = {
      wifi.home.priority = 101;
    };
  };

  networking.firewall.allowedTCPPorts = [
    seanimePort
    satisfactoryPort
    satisfactoryReliablePort
  ];
  networking.firewall.allowedUDPPorts = [
    satisfactoryPort
    enshroudedPort
  ];

  systemd.services.natpmp-satisfactory = natpmpService "satisfactory" [
    {
      port = satisfactoryPort;
      protocol = "udp";
    }
    {
      port = satisfactoryPort;
      protocol = "tcp";
    }
    {
      port = satisfactoryReliablePort;
      protocol = "tcp";
    }
  ];
  systemd.timers.natpmp-satisfactory = natpmpTimer;

  systemd.services.natpmp-enshrouded = natpmpService "enshrouded" [
    {
      port = enshroudedPort;
      protocol = "udp";
    }
  ];
  systemd.timers.natpmp-enshrouded = natpmpTimer;

  # Keep the game servers running with the lid closed; on battery it still suspends
  services.logind.settings.Login.HandleLidSwitchExternalPower = "ignore";

  nixpkgs.config.allowUnfreePackages = [
    "steam"
    "steam-unwrapped"
    "steamcmd"
  ];

  environment.systemPackages = with pkgs; [
    seanime
    steamcmd
  ];

  systemd.services.seanime-server = {
    description = "Seanime Server";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    serviceConfig = {
      ExecStart = ''
        ${pkgs.seanime}/bin/seanime \
          --host 0.0.0.0 \
          --port ${toString seanimePort} \
          --password encryptlater
      '';
      Restart = "always";
      DynamicUser = true;
      StateDirectory = "seanime";
      Environment = "XDG_CONFIG_HOME=/var/lib/seanime/${constants.directories.home.config}";
    };
  };
}

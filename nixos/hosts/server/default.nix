{
  config,
  lib,
  pkgs,
  ...
}:

let
  # Installation: temporarily set false to use router/Tailscale DNS before AdGuard runs.
  # Restore true once AdGuard answers DNS on 127.0.0.1, then rebuild.
  useAdguardDNS = true;
  # Installation: temporarily set false; restore true and rebuild before tailscale up.
  enableTailscale = true;
  lanInterface = "enp2s0";
  lanSubnet = "192.168.1.0/24";
in
{
  imports = [
    ../../profiles/x86-base.nix
    ../../modules/development.nix
    ../../modules/dotfiles.nix
    ./hardware-configuration.nix
    ./fan.nix
    ./traefik-recover.nix
  ];

  networking.hostName = lib.mkDefault "server";
  # Set to false for a fresh install until Secure Boot signing keys exist.
  boot.lanzaboote.enable = true;
  boot.loader.efi.canTouchEfiVariables = lib.mkDefault true;
  boot.loader.efi.efiSysMountPoint = lib.mkDefault "/boot/efi";
  hardware.enableRedistributableFirmware = true;
  hardware.cpu.intel.updateMicrocode = true;

  # Use the BIOS fan curve. Set true to enable the custom EQ14 curve.
  services.eq14FanCurve.enable = false;

  hardware.graphics = {
    enable = true;
    # VA-API and OpenCL for native host applications; containers ship their own.
    extraPackages = with pkgs; [
      intel-media-driver
      intel-compute-runtime
    ];
  };

  users.users.ivsopi3 = {
    isNormalUser = true;
    shell = pkgs.zsh;
    extraGroups = [
      "wheel"
      "docker"
      "networkmanager"
    ];
    openssh.authorizedKeys.keys = import ../../trusted-ssh-keys.nix;
    # Set the local login/sudo password during installation.
  };

  networking.useDHCP = false;
  networking.dhcpcd.enable = false;
  networking.networkmanager = {
    enable = true; # Includes nmcli and nmtui.
    dns = if useAdguardDNS then "none" else "default";
    unmanaged = [
      "interface-name:tailscale0"
      "interface-name:docker0"
      "interface-name:br-*"
    ];
    # Do not create DHCP profiles for otherwise unconfigured Ethernet ports.
    settings.main.no-auto-default = "*";
    ensureProfiles.profiles.server-lan = {
      connection = {
        id = "server-lan";
        type = "ethernet";
        interface-name = lanInterface;
        autoconnect = true;
      };
      ipv4 = {
        method = "manual";
        address1 = "192.168.1.228/24";
        gateway = "192.168.1.1";
        dns = if useAdguardDNS then "127.0.0.1;" else "192.168.1.1;";
        ignore-auto-dns = true;
      };
      ipv6.method = "auto";
    };
  };
  networking.nameservers = lib.optionals useAdguardDNS [ "127.0.0.1" ];
  # Expand short Tailscale names; AdGuard forwards this domain to 100.100.100.100.
  networking.search = lib.optionals useAdguardDNS [ "tail122f46.ts.net" ];
  hardware.bluetooth = {
    enable = true; # Includes bluez/bluetoothctl.
    powerOnBoot = true;
  };

  # Herdr reads the systemd user environment. Remove when programs.ssh.startAgent
  # exports SSH_AUTH_SOCK there too.
  # Home Manager handles this, but we'd add a dependency for one variable.
  environment.etc."environment.d/60-ssh-agent.conf".text = ''
    SSH_AUTH_SOCK=$XDG_RUNTIME_DIR/ssh-agent
  '';

  services.openssh = {
    enable = true;
    openFirewall = false;
    authorizedKeysInHomedir = false;
    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      AuthenticationMethods = "publickey";
    };
  };
  services.tailscale = {
    enable = enableTailscale;
    openFirewall = true; # UDP transport for direct peer connections only.
    useRoutingFeatures = "none";
    extraSetFlags = [ "--accept-dns=${if useAdguardDNS then "false" else "true"}" ];
    # Authenticate once with sudo tailscale up; state survives reboot.
  };

  programs.gnupg.agent = {
    enable = true;
    pinentryPackage = pkgs.pinentry-curses;
  };

  virtualisation.docker = {
    enable = true;
    enableOnBoot = true;
  };

  systemd.tmpfiles.rules = [
    "d /services/traefik/certs 0700 root root -"
  ];

  networking.firewall = {
    enable = true;
    checkReversePath = "loose";
    trustedInterfaces = [ "tailscale0" ];
    allowedTCPPorts = [ ];
    allowedUDPPorts = [ ];
  };
  networking.nftables = {
    enable = true;
    # Preserve Docker's and Tailscale's independently managed tables on reload.
    flushRuleset = false;
    tables.docker-ingress = {
      family = "inet";
      content = ''
        # Only the managed Compose bridges use br-sv-*. Do not change
        # connectivity for unrelated development networks.
        chain managed_input {
          type filter hook input priority -10; policy accept;
          ct state established,related accept
          iifname "br-sv-*" counter drop
        }
        chain forward {
          type filter hook forward priority -10; policy accept;
          ct state established,related accept
          iifname { "tailscale0", "lo", "docker0" } accept
          # No hairpin access via published ports. OIDC clients use
          # their own private link to Traefik instead of the host IP.
          iifname "br-sv-*" ct status dnat counter drop
          # AdGuard resolves tailnet names via MagicDNS.
          iifname "br-sv-1-0" ip daddr 100.100.100.100 meta l4proto { tcp, udp } th dport 53 accept
          iifname "br-sv-*" oifname "tailscale0" counter drop
          iifname "br-sv-*" oifname "${lanInterface}" ip daddr { 10.0.0.0/8, 100.64.0.0/10, 169.254.0.0/16, 172.16.0.0/12, 192.168.0.0/16 } counter drop
          iifname "br-sv-*" oifname "${lanInterface}" ip6 daddr { fc00::/7, fe80::/10 } counter drop
          iifname "br-*" accept
          # AdGuard serves household DNS; the host can use its loopback binding.
          iifname "${lanInterface}" ip saddr ${lanSubnet} ct status dnat tcp dport 53 ct original proto-dst 53 counter accept
          iifname "${lanInterface}" ip saddr ${lanSubnet} ct status dnat udp dport 53 ct original proto-dst 53 counter accept
          # Incoming torrent peers, including connections forwarded by the router.
          iifname "${lanInterface}" ct status dnat tcp dport 6881 ct original proto-dst 6881 counter accept
          iifname "${lanInterface}" ct status dnat udp dport 6881 ct original proto-dst 6881 counter accept
          # Published container ports bypass INPUT after DNAT.
          ct status dnat counter drop
          # Block direct routing from physical interfaces into Docker too.
          oifname "docker0" counter drop
          oifname "br-*" counter drop
        }
      '';
    };
  };
  systemd.services.docker = {
    requires = [ "nftables.service" ];
    after = [ "nftables.service" ];
  };

  # Keep an unattended server awake.
  systemd.targets = {
    sleep.enable = false;
    suspend.enable = false;
    hibernate.enable = false;
    hybrid-sleep.enable = false;
    suspend-then-hibernate.enable = false;
  };

  # Allow wheel members to read CPU energy and Intel GPU performance counters.
  security.wrappers.btop = {
    source = "${pkgs.btop}/bin/btop";
    owner = "root";
    group = "wheel";
    permissions = "u+rx,g+rx,o-rwx";
    capabilities = "cap_perfmon,cap_dac_read_search+ep";
  };

  environment.systemPackages = with pkgs; [
    sbctl
    docker-compose
    pass
    (runCommand "docker-credential-pass" { } ''
      mkdir -p "$out/bin"
      ln -s ${docker-credential-helpers}/bin/docker-credential-pass "$out/bin/"
    '')
    dnsutils
    doggo
    ffmpeg-full
    restic
    btop
    lm_sensors
  ];

  system.stateVersion = "26.05";
}

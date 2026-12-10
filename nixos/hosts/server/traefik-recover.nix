{
  config,
  lib,
  pkgs,
  ...
}:

{
  systemd.services.traefik-recover = lib.mkIf config.services.tailscale.enable {
    description = "Ensure Traefik is reachable after the Tailscale address is assigned";
    wantedBy = [ "docker.service" ];
    requires = [ "docker-proxy-network.service" ];
    wants = [ "tailscaled.service" ];
    after = [
      "docker-proxy-network.service"
      "tailscaled.service"
    ];
    partOf = [ "docker.service" ];
    path = [
      config.services.tailscale.package
      config.virtualisation.docker.package
      pkgs.curl
      pkgs.docker-compose
      pkgs.iproute2
    ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      User = "ivsopi3";
      WorkingDirectory = "/home/ivsopi3/server/docker/traefik";
      TimeoutStartSec = "3min";
      Restart = "on-failure";
      RestartSec = "15s";
    };
    script = ''
      echo "Waiting for the Tailscale IPv4 address on tailscale0"
      until tailscale_ip=$(tailscale ip -4 2>/dev/null) && [ -n "$tailscale_ip" ] \
        && ip -4 -o addr show dev tailscale0 2>/dev/null | grep -F " $tailscale_ip/" >/dev/null; do
        sleep 2
      done

      health_url=http://127.0.0.1:8089/ping
      if curl --fail --silent --max-time 5 --output /dev/null "$health_url"; then
        exit 0
      fi

      # A failed Docker boot restore can leave a running process without its ports.
      docker-compose up -d --no-deps --force-recreate --pull never --wait --wait-timeout 90 traefik
      curl --fail --silent --show-error --max-time 5 --output /dev/null "$health_url"
    '';
  };
}

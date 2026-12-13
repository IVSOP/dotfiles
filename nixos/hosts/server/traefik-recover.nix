{
  config,
  lib,
  pkgs,
  ...
}:

{
  systemd.services.traefik-recover = lib.mkIf config.services.tailscale.enable {
    description = "Ensure Traefik and Sablier routes are ready after Docker starts";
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
      pkgs.getent
      pkgs.iproute2
      pkgs.jq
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

      set -o pipefail
      admin_url=http://127.0.0.1:8089
      traefik_state() {
        if ! curl -fsS --max-time 5 -o /dev/null "$admin_url/ping"; then
          echo unreachable
          return
        fi

        # Inspect the routes without sending requests that wake sleeping apps.
        curl -fsS --max-time 5 "$admin_url/api/rawdata" | jq -er '
          .routers as $routers
          | [.middlewares[] | select(.plugin.sablier)]
          | if length == 0 then "waiting for Sablier configuration"
            elif all(.status == "disabled") then "Sablier plugin disabled"
            elif all(.status == "enabled" and (.usedBy | length > 0)
                     and all(.usedBy[]; $routers[.].status == "enabled")) then "ready"
            else "waiting for Sablier routes"
            end'
      }

      state=$(traefik_state)
      echo "Traefik: $state"
      case "$state" in
        ready) exit 0 ;;
        unreachable|"Sablier plugin disabled") ;;
        *) exit 1 ;; # Retry incomplete provider data without cycling the proxy.
      esac

      # Tailscale can be up before AdGuard can resolve the plugin registry.
      if ! timeout 10 getent ahostsv4 plugins.traefik.io >/dev/null; then
        echo "Waiting for DNS resolution of plugins.traefik.io" >&2
        exit 1
      fi

      # A failed Docker boot restore can leave a running process without its ports.
      docker-compose up -d --no-deps --force-recreate --pull never --wait --wait-timeout 90 traefik
      state=$(traefik_state)
      echo "Traefik after recreation: $state"
      [ "$state" = ready ]
    '';
  };
}

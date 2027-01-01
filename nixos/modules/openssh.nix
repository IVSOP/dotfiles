{ lib, pkgs, ... }:

let
  pins = import ../pins.nix;
in
{
  # sshd and ssh-agent both default to the client package.
  programs.ssh.package = lib.mkIf (pins ? openssh) (
    pkgs.openssh.overrideAttrs (old: {
      inherit (pins.openssh) version;
      src = pkgs.fetchurl {
        url = "mirror://openbsd/OpenSSH/portable/openssh-${pins.openssh.version}.tar.gz";
        inherit (pins.openssh) hash;
      };

      # As in nixpkgs PR #608642, omit the 10.6-only fix included upstream.
      patches = builtins.filter (
        patch: (patch.name or "") != "openssh-auth-passwd-include-stdlib.patch"
      ) old.patches;
    })
  );
}

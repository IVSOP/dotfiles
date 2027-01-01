# Manual pins. Package definitions and the update reminder read these values.
# Fixed flake input commits are declared in flake.nix and recorded in flake.lock.
{
  # Remove this entry to use the OpenSSH version shipped by nixpkgs.
  openssh = {
    version = "10.7p2";
    hash = "sha256-FvkQB64LlzC6+qLV8uzwheA+gV0sQoPDJbS/uyDRJGA=";
  };
  codex = {
    version = "0.177.3";
    hashes = {
      x86_64-linux = "sha256-OFrSO6blyD/s09uo4B8Dsao/htGD4IKKDnr4aZ8NuFA=";
      aarch64-linux = "sha256-osyAy4T3KSFtDFIwSss1jN5vCJmxUwa7yB6ZXs7lUAI=";
    };
  };
  tracy = {
    attribute = "tracy_0_13";
    version = "0.13.1";
  };
}

# Manual pins. Package definitions and the update reminder read these values.
# Fixed flake input commits are declared in flake.nix and recorded in flake.lock.
{
  anchor.version = "1.0.2";
  codex = {
    version = "0.177.3";
    hashes = {
      x86_64-linux = "sha256-OFrSO6blyD/s09uo4B8Dsao/htGD4IKKDnr4aZ8NuFA=";
      aarch64-linux = "sha256-osyAy4T3KSFtDFIwSss1jN5vCJmxUwa7yB6ZXs7lUAI=";
    };
  };
  solanaCli.version = "4.0.3";
  tracy = {
    attribute = "tracy_0_13";
    version = "0.13.1";
  };
  solanaPlatformTools.version = "v1.58";
  cargoBuildSbf.version = "4.5.0";
}

{ lib, ... }:

let
  pin = (import ../pins.nix).codex;
in
{
  nixpkgs.overlays = [
    (final: _prev: {
      codex = final.stdenvNoCC.mkDerivation {
        pname = "codex";
        inherit (pin) version;

        src = final.fetchurl {
          url = "https://github.com/openai/codex/releases/download/rust-v${pin.version}/codex-package-${final.stdenv.hostPlatform.parsed.cpu.name}-unknown-linux-musl.tar.gz";
          hash = pin.hashes.${final.stdenv.hostPlatform.system};
        };
        sourceRoot = ".";
        nativeBuildInputs = [
          final.installShellFiles
          final.jq
          final.patchelf
        ];
        # Codex verifies the hashes of bundled executables and voice libraries.
        dontFixup = true;

        installPhase = ''
          runHook preInstall
          mkdir -p "$out"
          cp -r bin codex-package.json codex-path codex-resources "$out/"

          # The voice helper uses glibc even in the musl CLI bundle.
          voiceDir=codex-resources/voice
          voiceHost="$voiceDir/bin/codex-voice-host"
          patchelf --set-interpreter ${final.stdenv.cc.bintools.dynamicLinker} "$out/$voiceHost"
          hash=$(sha256sum "$out/$voiceHost" | cut -d ' ' -f 1)
          jq --arg path "$voiceHost" --arg hash "$hash" '.sha256[$path] = $hash' \
            "$voiceDir/manifest.json" > "$out/$voiceDir/manifest.json"

          ${lib.optionalString (final.stdenv.buildPlatform.canExecute final.stdenv.hostPlatform) ''
            installShellCompletion --cmd codex \
              --bash <("$out/bin/codex" completion bash) \
              --fish <("$out/bin/codex" completion fish) \
              --zsh <("$out/bin/codex" completion zsh)
          ''}
          runHook postInstall
        '';

        meta = {
          description = "OpenAI Codex command-line coding agent";
          homepage = "https://github.com/openai/codex";
          license = lib.licenses.asl20;
          mainProgram = "codex";
          platforms = builtins.attrNames pin.hashes;
        };
      };
    })
  ];
}

# Solana CLI, Anchor, and the SBF tools are pinned independently of general Rust.
{
  inputs,
  pkgs,
  ...
}:

let
  pins = import ../pins.nix;
  solanaPkgs = import inputs.nixpkgs-solana { inherit (pkgs.stdenv.hostPlatform) system; };
  anchorPackage =
    (import inputs.nixpkgs-anchor { inherit (pkgs.stdenv.hostPlatform) system; }).anchor;

  # 1.0.2, from the last nixpkgs that packaged it; this system's nixpkgs
  # ships 1.1.2. Imported bare, without the system's overlays.
  anchorPinned =
    assert anchorPackage.version == pins.anchor.version;
    pkgs.symlinkJoin {
      name = "anchor-${pins.anchor.version}";
      paths = [ anchorPackage ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        wrapProgram $out/bin/anchor --prefix PATH : ${anchorCargoShim}/bin:${pkgs.rustup}/bin
      '';
    };

  # Anchor 1.0.2 hardcodes v1.52. Redirect only its build invocation to
  # our pinned tools; direct cargo-build-sbf calls keep their CLI overrides.
  anchorCargoShim = pkgs.writeShellScriptBin "cargo" ''
    if [ "$1" = "build-sbf" ] && [ "$2" = "--tools-version" ] && [ "$3" = "v1.52" ]; then
      shift 3
      exec ${pkgs.rustup}/bin/cargo build-sbf --tools-version ${platformTools.version} "$@"
    fi
    exec ${pkgs.rustup}/bin/cargo "$@"
  '';

  # Temporary workaround: nixpkgs' cargoSetupHook now requires system libraries
  # that solana-cli 4.0.3 omits. After future nixpkgs/Solana updates, try removing
  # this override and rebuilding; keep just `solanaCli = solanaPkgs.solana-cli;` once
  # it builds successfully without the workaround.
  solanaCli =
    assert solanaPkgs.solana-cli.version == pins.solanaCli.version;
    solanaPkgs.solana-cli.overrideAttrs (old: {
      buildInputs = (old.buildInputs or [ ]) ++ [
        solanaPkgs.zstd
        solanaPkgs.zlib
        # Agave enables unprefixed_malloc_on_supported_platforms. This helper
        # supplies a matching allocator and sets JEMALLOC_OVERRIDE for Cargo.
        solanaPkgs.rust-jemalloc-sys-unprefixed
      ];
    });

  # The upstream Agave bundle includes spl-token alongside the Nix-packaged CLI tools.
  splToken = pkgs.stdenv.mkDerivation rec {
    pname = "agave-spl-token";
    version = pins.solanaCli.version;

    src = pkgs.fetchurl {
      url = "https://github.com/anza-xyz/agave/releases/download/v${version}/solana-release-x86_64-unknown-linux-gnu.tar.bz2";
      hash = "sha256-UKbtBHTJWOHOP7opj0X8HNMRfbXF3yU8wMfYyCfoE6g=";
    };

    nativeBuildInputs = [ pkgs.autoPatchelfHook ];
    buildInputs = [
      pkgs.stdenv.cc.cc.lib
      pkgs.udev
    ];

    dontUnpack = true;
    installPhase = ''
      runHook preInstall
      tar -xjf "$src" solana-release/bin/spl-token
      install -Dm755 solana-release/bin/spl-token "$out/bin/spl-token"
      runHook postInstall
    '';

    meta.platforms = [ "x86_64-linux" ];
  };

  platformTools = import ./solana-platform-tools.nix { inherit pkgs; };

  # What `anchor build` shells out to, pinned independently of solana-cli.
  # Upstream now releases the builder from its own repository.
  cargoBuildSbf = pkgs.rustPlatform.buildRustPackage rec {
    pname = "solana-cargo-build-sbf";

    # Pinned separately from pkgs.solana-cli so nixpkgs bumps can't move
    # cargoHash or break the postPatch below.
    version = pins.cargoBuildSbf.version;
    src = pkgs.fetchFromGitHub {
      owner = "anza-xyz";
      repo = "cargo-build-sbf";
      tag = "cargo-build-sbf@v${version}";
      hash = "sha256-67ZdFbKFqZHU2odJoyZ2GLBL7F4QVcNhg6DjYZIEV2s=";
    };

    cargoHash = "sha256-2KsSpuxc4/1+8e4Wu4T+Pzd3wK/22Dus7kYDSkiZ0MQ=";

    buildInputs = [
      pkgs.openssl
      pkgs.bzip2
    ];

    # Match the Nix-provided tools so direct builds do not fetch another copy.
    # Preserve the existing v0 target; migrating programs to SBPFv3 is separate.
    postPatch = ''
      substituteInPlace cargo-build-sbf/src/toolchain.rs \
        --replace-fail 'DEFAULT_PLATFORM_TOOLS_VERSION: &str = "v1.57"' \
                       'DEFAULT_PLATFORM_TOOLS_VERSION: &str = "${platformTools.version}"'
      substituteInPlace cargo-build-sbf/src/bin/{build_sbf,test_sbf}.rs \
        --replace-fail '.default_value("v3")' '.default_value("v0")'
    '';

    cargoBuildFlags = [
      "-p"
      "cargo-build-sbf"
    ];

    doCheck = false; # suite wants network and a toolchain

    nativeBuildInputs = [
      pkgs.pkg-config
      pkgs.makeWrapper
    ];
    postInstall = ''
      wrapProgram $out/bin/cargo-build-sbf --prefix PATH : ${pkgs.rustup}/bin
      wrapProgram $out/bin/cargo-test-sbf  --prefix PATH : ${pkgs.rustup}/bin
    '';
  };
in
{
  environment.systemPackages = [
    solanaCli # solana, solana-keygen, test-validator
    splToken
    anchorPinned
    cargoBuildSbf
  ];
}

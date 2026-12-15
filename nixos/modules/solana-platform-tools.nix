{ pkgs }:

# Link this toolchain into each user's Solana cache so cargo-build-sbf
# skips downloading and patching its own copy.
pkgs.stdenv.mkDerivation rec {
  pname = "solana-platform-tools";
  version = (import ../pins.nix).solanaPlatformTools.version; # Rust 1.95.0 / LLVM 22

  src = pkgs.fetchurl {
    url = "https://github.com/anza-xyz/platform-tools/releases/download/${version}/platform-tools-linux-x86_64.tar.bz2";
    hash = "sha256-e4LrQgta69HlWQ2wriXFI+ygZyTUI4rgITlpBTVjbDc=";
  };

  sourceRoot = "."; # tarball has no top-level dir

  nativeBuildInputs = [ pkgs.autoPatchelfHook ];
  buildInputs = [
    pkgs.stdenv.cc.cc.lib
    pkgs.zlib
    pkgs.libedit
    pkgs.ncurses
    pkgs.xz
    pkgs.libxml2
  ];

  # Both only affect lldb, which nothing here uses.
  autoPatchelfIgnoreMissingDeps = [ "libpython3.10.so.1.0" ];
  dontCheckForBrokenSymlinks = true;

  dontStrip = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -r rust llvm version.md $out/
    runHook postInstall
  '';

  # nixpkgs ships libedit.so.0 and libxml2.so.16; these want .so.2. Must
  # run before autoPatchelf resolves deps.
  preFixup = ''
    while IFS= read -r -d ''' f; do
      if [ "$(head -c 4 "$f" | od -An -tx1 | tr -d ' \n')" = "7f454c46" ]; then
        patchelf \
          --replace-needed libedit.so.2 libedit.so \
          --replace-needed libxml2.so.2 libxml2.so \
          "$f" 2>/dev/null || true
      fi
    done < <(find $out -type f -print0)
  '';
}

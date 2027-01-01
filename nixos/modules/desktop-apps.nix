{
  inputs,
  lib,
  pkgs,
  ...
}:

{
  nixpkgs.overlays = [ inputs.nix4vscode.overlays.default ];

  environment.systemPackages = with pkgs; [
    # libavif's pixbuf loader rejects valid AVIFs with a 28-byte ftyp box.
    # Override its thumbnailer with FFmpeg, which handles those files too.
    (lib.hiPrio (
      pkgs.writeTextDir "share/thumbnailers/avif.thumbnailer" ''
        [Thumbnailer Entry]
        TryExec=${pkgs.ffmpegthumbnailer}/bin/ffmpegthumbnailer
        Exec=${pkgs.ffmpegthumbnailer}/bin/ffmpegthumbnailer -i %i -o %o -s %s -t 0
        MimeType=image/avif;
      ''
    ))

    (lib.hiPrio rust-analyzer) # Prefer this over rustup's proxy.
    (vscode-with-extensions.override {
      vscodeExtensions =
        pkgs.nix4vscode.forVscode [
          "anthropic.claude-code"
          "astro-build.astro-vscode"
          "dtoplak.vscode-glsllint"
          "expertlsp.expert"
          "fwcd.kotlin"
          "golang.go"
          "ianandhum.protobuf-support"
          "jeff-hykin.polacode-2019"
          "jgclark.vscode-todo-highlight"
          "llvm-vs-code-extensions.vscode-clangd"
          "ms-dotnettools.csdevkit"
          "ms-dotnettools.csharp"
          "ms-dotnettools.vscode-dotnet-runtime"
          "ms-python.debugpy"
          "ms-python.python"
          "ms-python.vscode-pylance"
          "ms-python.vscode-python-envs"
          "ms-toolsai.jupyter"
          "ms-toolsai.jupyter-keymap"
          "ms-toolsai.jupyter-renderers"
          "ms-toolsai.vscode-jupyter-cell-tags"
          "ms-toolsai.vscode-jupyter-slideshow"
          "ms-vscode.hexeditor"
          "ms-vsliveshare.vsliveshare"
          "myriad-dreamin.tinymist"
          "naumovs.color-highlight"
          "pgourlain.erlang"
          "polymeilex.wgsl"
          "raczzalan.webgl-glsl-editor"
          "redhat.java"
          "redhat.vscode-xml"
          "rickynormandeau.mariana-pro"
          "slevesque.shader"
          "streetsidesoftware.code-spell-checker"
          "svelte.svelte-vscode"
          "tamasfe.even-better-toml"
          "tomoki1207.pdf"
          "vadimcn.vscode-lldb"
          "visualstudiotoolsforunity.vstuc"
          "vscjava.vscode-gradle"
          "vscjava.vscode-maven"
          "wakatime.vscode-wakatime"
        ]
        ++ [
          vscode-extensions.rust-lang.rust-analyzer

          # Restore "ivsop.iana" above once nix4vscode has 0.0.4.
          (vscode-utils.extensionFromVscodeMarketplace {
            publisher = "IVSOP";
            name = "iana";
            version = "0.0.4";
            hash = "sha256-uDPYiZu206MUZDP5mMXgLjlLV61ygUdxIdGuYj+uOUE=";
          })
        ];
    })
  ];

  programs.obs-studio = {
    enable = true;
    plugins = [ pkgs.obs-studio-plugins.droidcam-obs ];
  };

  # ── LocalSend ────────────────────────────────────────────────────────
  programs.localsend = {
    enable = true;
    # Flutter's executable needs libz.so.1 directly. Adding a build input
    # alone does not put zlib in its runtime search path.
    package = pkgs.localsend.overrideAttrs (old: {
      postFixup = (old.postFixup or "") + ''
        ${lib.getExe pkgs.patchelf} --add-rpath ${lib.makeLibraryPath [ pkgs.zlib ]} \
          "$out/app/localsend/localsend_app"
      '';
    });
    openFirewall = false;
  };

  # ── Browsers ─────────────────────────────────────────────────────────
  # Offer standalone ML-KEM-1024 and default to HTTPS-only browsing.
  programs.chromium = {
    enable = true;
    extraOpts.PreferSlowKexAlgorithms = "cnsa2";
    extraOptsRecommended.HttpsOnlyMode = "force_enabled";
  };

  programs.firefox = {
    enable = true;
    policies = {
      CNSA2KeyAgreementEnabled = true;
      HttpsOnlyMode = "enabled";
      ExtensionSettings =
        let
          ext = slug: {
            install_url = "https://addons.mozilla.org/firefox/downloads/latest/${slug}/latest.xpi";
            installation_mode = "force_installed";
            private_browsing = true;
          };
        in
        {
          "addon@darkreader.org" = ext "darkreader";
          "{47a97a22-13b8-410a-9bd8-2bf689498872}" = ext "perfectdarktheme";
          "iron-wallet@naps62.com" = ext "ethui";
          "webextension@metamask.io" = ext "ether-metamask";
          "{7c42eea1-b3e4-4be4-a56f-82a5852b12dc}" = ext "phantom-app";
          "{a4c4eda4-fb84-4a84-b4a1-f7c1cbf2a1ad}" = ext "refined-github-";
          "uBlock0@raymondhill.net" = ext "ublock-origin";
        };
      Preferences = {
        # Restore the previous session on startup.
        "browser.startup.page" = {
          Value = 3;
          Status = "locked";
        };
        # Open new tabs immediately to the right of the current one.
        "browser.tabs.insertAfterCurrent" = {
          Value = true;
          Status = "locked";
        };
        # Keep web content dark alongside the installed browser theme.
        "layout.css.prefers-color-scheme.content-override" = {
          Value = 0;
          Status = "locked";
        };
      };
    };
  };
}

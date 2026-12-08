{ config, pkgs, ... }:

let
  # The custom keybindings need cmd on macOS and ctrl on Linux.
  mod = if pkgs.stdenv.isDarwin then "cmd" else "ctrl";

  # anthropic.claude-code is fetched directly from the VS Code Marketplace
  # instead of via nix-vscode-extensions below: that input is pinned by
  # commit in its flake.nix url (see flake.nix) because upstream dropped
  # x86_64-darwin support afterward, so its extension snapshot is frozen and
  # won't move on `nix flake update`. Claude Code ships too often to wait on
  # an unpin, so it needs a manual bump here instead.
  #
  # claude-code publishes a DIFFERENT .vsix per platform (confirmed: linux-x64,
  # linux-arm64, and darwin-x64 all hash differently for the same version) —
  # fetching without `arch` pulls whatever the Marketplace defaults to, which
  # is missing webview assets and renders a blank sidebar. Always set `arch`.
  #
  # To bump: for each targetPlatform below, run
  #   nix-prefetch-url "https://anthropic.gallery.vsassets.io/_apis/public/gallery/publisher/anthropic/extension/claude-code/<new-version>/assetbyname/Microsoft.VisualStudio.Services.VSIXPackage?targetPlatform=<targetPlatform>"
  # and update version/sha256 below with the results.
  claudeCodeVersion = "2.1.326";
  claudeCodeSha256 =
    {
      x86_64-linux = "0cb8in1kkhn0nyl0xm6iwdv4vj8k047jl3izya72gi7xzf1yzw1d"; # linux-x64
      aarch64-linux = "1h7fzmba21dfdggnx3486cr7c001clvkbrvs5wflzh31v1fdia45"; # linux-arm64
      x86_64-darwin = "1509wkm25nxbvkwpwx6als74v2q25mjyvv5j0zl55d9430vpxi0l"; # darwin-x64
    }
    .${pkgs.stdenv.hostPlatform.system};
  claudeCodeArch =
    {
      x86_64-linux = "linux-x64";
      aarch64-linux = "linux-arm64";
      x86_64-darwin = "darwin-x64";
      aarch64-darwin = "darwin-arm64";
    }
    .${pkgs.stdenv.hostPlatform.system};

  claudeCode = pkgs.vscode-utils.extensionFromVscodeMarketplace {
    publisher = "anthropic";
    name = "claude-code";
    version = claudeCodeVersion;
    arch = claudeCodeArch;
    sha256 = claudeCodeSha256;
  };

  # ms-vscode.cpptools ships native binaries (cpptools, debugAdapters). On
  # Linux the nixpkgs build patches them to run on NixOS. Neither nixpkgs nor
  # nix-vscode-extensions offers it on x86_64-darwin, so the MacBook fetches
  # the darwin-x64 VSIX directly (macOS binaries need no patching). Bump the
  # same way as claude-code above, with publisher ms-vscode and
  # targetPlatform=darwin-x64.
  cpptools =
    if pkgs.stdenv.isLinux then
      pkgs.vscode-extensions.ms-vscode.cpptools
    else
      pkgs.vscode-utils.extensionFromVscodeMarketplace {
        publisher = "ms-vscode";
        name = "cpptools";
        version = "1.31.5";
        arch = "darwin-x64";
        sha256 = "0jaq7s4ad9jkgb00bqnbp63z1hykph7jrxy589dw157cbkjj49py";
      };
in
{
  programs.vscode = {
    enable = true;
    # On NixOS, GDM autologin leaves the GNOME login keyring locked (no
    # password is typed to unlock it), so VS Code prompts for the keyring
    # password on first launch. Use VS Code's own secret store instead.
    # macOS uses Keychain and is unaffected.
    package =
      if pkgs.stdenv.isLinux then
        pkgs.vscode.override { commandLineArgs = "--password-store=basic"; }
      else
        pkgs.vscode;

    # Extensions are fully declarative: anything installed through the UI
    # disappears on the next rebuild. Add new extensions here instead.
    mutableExtensionsDir = false;

    profiles.default = {
      # Official Extensions in pkgs.vscode-extensions
      extensions =
        with pkgs.vscode-extensions;
        [
          ms-azuretools.vscode-docker
          ms-toolsai.jupyter
          # davidanson.vscode-markdownlint
          github.vscode-github-actions
          hashicorp.terraform
          # C/C++: the extension pack is only a manifest; with an immutable
          # extensions dir its members are not auto-installed, so list them.
          ms-vscode.cpptools-extension-pack
          ms-vscode.cmake-tools
          oderwat.indent-rainbow
          pkief.material-icon-theme
          redhat.vscode-yaml
          shd101wyy.markdown-preview-enhanced
          tamasfe.even-better-toml
        ]
        # Marketplace Extensions not packaged in pkgs.vscode-extensions.
        # Sourced from nix-vscode-extensions, which tracks the VS Code
        # Marketplace directly, so these stay current via `nix flake update`
        # with no manual version/sha256 pins to maintain.
        ++ (with pkgs.vscode-marketplace; [
          jnoortheen.nix-ide
          janisdd.vscode-edit-csv
          tomoki1207.pdf
          ahmadawais.shades-of-purple
          bahramjoharshamshiri.hcl-lsp
          brunnerh.insert-unicode
          dnut.rewrap-revived
          janne252.fontawesome-autocomplete
          ms-python.vscode-python-envs
          ms-python.vscode-pylance
          ms-python.debugpy
          ms-python.python
          ms-vscode-remote.remote-ssh
          ms-vscode.cpptools-themes # member of cpptools-extension-pack
        ])
        ++ [
          claudeCode
          cpptools
        ];

      keybindings = [
        {
          key = "shift+${mod}+0";
          command = "editor.action.detectIndentation";
        }
        {
          key = "shift+${mod}+9";
          command = "editor.action.indentationToSpaces";
        }
      ];

      userSettings = {
        # ── Language-specific overrides ─────────────────────────────────────
        "[markdown]" = {
          # Don't ignore whitespace-only diffs in Markdown
          "diffEditor.ignoreTrimWhitespace" = false;
          "editor.formatOnSave" = true;
        };
        "[terraform]" = {
          # Format Terraform files with the official HashiCorp extension on save
          "editor.defaultFormatter" = "hashicorp.terraform";
          "editor.formatOnSave" = true;
        };
        "[terraform-vars]" = {
          # Same formatter rules for *.tfvars files
          "editor.defaultFormatter" = "hashicorp.terraform";
          "editor.formatOnSave" = true;
        };

        # ── Claude Code ───────────────────────────────────────────────────────
        # Dismissing onboarding writes this key; settings.json is a read-only
        # nix store symlink, so the write fails and VS Code opens the file.
        "claudeCode.hideOnboarding" = true;

        # ── Editors / diff ───────────────────────────────────────────────────
        "diffEditor.ignoreTrimWhitespace" = false;
        "diffEditor.wordWrap" = "on";
        "editor.cursorBlinking" = "smooth";
        "editor.cursorSmoothCaretAnimation" = "on";
        "editor.fontFamily" = "JetBrainsMono Nerd Font";
        "editor.fontLigatures" = true;
        "editor.formatOnSave" = true;
        "editor.guides.bracketPairs" = "active";
        "editor.minimap.enabled" = false;
        "editor.rulers" = [
          80
          120
        ];
        "editor.smoothScrolling" = true;
        "editor.stickyScroll.enabled" = true;
        "editor.wordWrap" = "on";

        # ── Explorer ──────────────────────────────────────────────────────────
        "explorer.compactFolders" = false;
        "explorer.confirmDragAndDrop" = false;

        # ── Files ─────────────────────────────────────────────────────────────
        "files.associations" = {
          "*.hcl" = "terraform";
          "*.tf.*" = "terraform";
          "terragrunt.hcl" = "terragrunt";
        };
        "files.autoSave" = "onFocusChange";
        "files.insertFinalNewline" = true;
        "files.trimFinalNewlines" = false;
        "files.trimTrailingWhitespace" = true;
        "files.watcherExclude" = {
          "**/.terraform/**" = true;
          "**/.git/**" = true;
        };
        "search.exclude" = {
          "**/.terraform/**" = true;
          "**/*.tfstate*" = true;
        };

        # ── Markdown preview ──────────────────────────────────────────────────
        "markdown-preview-enhanced.enablePreviewZenMode" = false;

        # ── Icons / theme ─────────────────────────────────────────────────────
        "material-icon-theme.activeIconPack" = "react";

        # ── Nix ───────────────────────────────────────────────────────────────
        # Enable the Nix language server.
        "nix.enableLanguageServer" = true;
        # Set nixfmt as the formatter.
        "nix.formatterPath" = "${pkgs.nixfmt}/bin/nixfmt";
        "nix.editor.formatOnSave" = true;
        "nix.editor.defaultFormatter" = "jnoortheen.nix-ide";
        # Use nixd for language server features.
        "nix.serverPath" = "${pkgs.nixd}/bin/nixd";
        "nix.serverSettings" = {
          "nixd" = {
            # Run nixfmt when formatting.
            "formatting" = {
              "command" = [ "nixfmt" ];
            };
            # Completion + hover docs for NixOS and home-manager options
            # while editing this repo.
            "options" = {
              "nixos" = {
                "expr" =
                  "(builtins.getFlake \"${config.home.homeDirectory}/nixos-config\").nixosConfigurations.nixos.options";
              };
              "home-manager" = {
                "expr" =
                  "(builtins.getFlake \"${config.home.homeDirectory}/nixos-config\").nixosConfigurations.nixos.options.home-manager.users.type.getSubOptions [ ]";
              };
            };
          };
        };

        # ── Remote-SSH ────────────────────────────────────────────────────────
        # Workspace-scoped extensions run in the extension host ON the remote,
        # next to the code they analyze, so they must be installed there. This
        # list is auto-installed into ~/.vscode-server/extensions on connect.
        #
        # Caveat to the "fully declarative" claim above: nix does NOT manage
        # those. mutableExtensionsDir and the nix-built extension set govern
        # ~/.vscode/extensions on whichever host runs the CLIENT. The remote
        # copies are fetched from the Marketplace at runtime, live in $HOME,
        # and survive nix-collect-garbage. Only the list below is declarative.
        #
        # Deliberately excluded: jnoortheen.nix-ide, because nix.serverPath /
        # nix.formatterPath below are absolute MacBook store paths that do not
        # exist on dp21 (nixd is not installed there at all).
        "remote.SSH.defaultExtensions" = [
          "ms-python.python"
          "ms-python.vscode-pylance"
          "ms-python.debugpy"
          "ms-python.vscode-python-envs"
          "anthropic.claude-code"
          "redhat.vscode-yaml" # compose files in media-server
          "ms-azuretools.vscode-docker" # podman stack on dp21
        ];

        # ── Telemetry ─────────────────────────────────────────────────────────
        "redhat.telemetry.enabled" = false;

        # ── Updates ───────────────────────────────────────────────────────────
        # VS Code is managed via Nix (pkgs.vscode), so disable its built-in
        # self-updater. Otherwise it repeatedly prompts macOS to install a
        # privileged helper tool to replace the (read-only) Nix store app.
        "update.mode" = "none";
        "extensions.autoUpdate" = false;
        "extensions.autoCheckUpdates" = false;

        # ── Terminal ──────────────────────────────────────────────────────────
        # Don't block shutdown/logout asking to kill running terminal processes
        "terminal.integrated.confirmOnExit" = "never";
        "terminal.integrated.confirmOnKill" = "never";
        "terminal.integrated.cursorStyle" = "line";
        "terminal.integrated.fontFamily" = "JetBrainsMono Nerd Font";
        "terminal.integrated.smoothScrolling" = true;
        # Use zsh as the default terminal profile.
        "terminal.integrated.defaultProfile.linux" = "zsh";
        # Define the zsh profile path and login args.
        # Resolved via PATH rather than an absolute ${pkgs.zsh} store path on
        # purpose. This key is only consulted when the terminal's platform is
        # Linux — which on the MacBook means exclusively inside a Remote-SSH
        # window, where a Darwin store path does not exist and the terminal
        # would fail to open. Both Linux hosts set programs.zsh.enable, so the
        # bare name resolves locally and remotely.
        "terminal.integrated.profiles.linux" = {
          "zsh" = {
            "path" = "zsh";
            "args" = [ "-l" ];
          };
        };

        # ── Window / Workbench ───────────────────────────────────────────────
        # Never ask before closing; unsaved files survive via hot exit instead
        "window.confirmBeforeClose" = "never";
        "files.hotExit" = "onExitAndWindowClose";
        "window.newWindowProfile" = "Default";
        "workbench.activityBar.location" = "bottom";
        "workbench.colorCustomizations" = {
          "sideBar.foreground" = "#dadee6";
        };
        "workbench.colorTheme" = "Shades of Purple";
        "workbench.editor.enablePreview" = false;
        "workbench.iconTheme" = "material-icon-theme";
        "workbench.list.smoothScrolling" = true;
        "workbench.sideBar.location" = "right";
        "workbench.tree.indent" = 10;
        "workbench.tree.renderIndentGuides" = "always";
      };
    };
  };
}

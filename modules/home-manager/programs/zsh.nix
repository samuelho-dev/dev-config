{
  config,
  lib,
  pkgs,
  inputs ? {},
  ...
}: {
  options.dev-config.zsh = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable dev-config zsh setup";
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.zsh;
      description = "Zsh package to use";
    };

    zshrcSource = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = ''
        Optional custom .zshrc source. By default Home Manager generates .zshrc
        with the configured plugins, completion, and initialization.
      '';
      example = lib.literalExpression ''"''${inputs.dev-config}/zsh/.zshrc"'';
    };

    zprofileSource = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "Optional custom .zprofile source; by default Home Manager generates it";
      example = lib.literalExpression ''"''${inputs.dev-config}/zsh/.zprofile"'';
    };

    p10kSource = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default =
        if inputs ? dev-config
        then "${inputs.dev-config}/zsh/.p10k.zsh"
        else null;
      description = "Path to Powerlevel10k theme configuration";
      example = lib.literalExpression ''"''${inputs.dev-config}/zsh/.p10k.zsh"'';
    };

    # Declarative options
    enableCompletion = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable zsh completion system";
    };

    enableAutosuggestions = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable fish-like autosuggestions";
    };

    enableSyntaxHighlighting = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable syntax highlighting";
    };
  };

  config = lib.mkIf config.dev-config.zsh.enable {
    programs.zsh = {
      enable = true;
      package = config.dev-config.zsh.package;
      enableCompletion = config.dev-config.zsh.enableCompletion;
      autosuggestion.enable = config.dev-config.zsh.enableAutosuggestions;
      syntaxHighlighting.enable = config.dev-config.zsh.enableSyntaxHighlighting;

      # Login shells can run Homebrew's path_helper after sessionPath. Reassert
      # the native/Home Manager launchers in generated .zprofile too.
      profileExtra = lib.mkIf (config.dev-config.zsh.zprofileSource == null) ''
        path=("$HOME/.local/bin" "$HOME/.nix-profile/bin" "/etc/profiles/per-user/$USER/bin" $path)
        # Per-user Docker Desktop installs keep docker-credential-desktop here, not /usr/local/bin.
        [[ -d "$HOME/.docker/bin" ]] && path+=("$HOME/.docker/bin")
        typeset -U path
        export PATH
      '';

      # Initialization content with proper ordering for optimal shell startup
      initContent = lib.mkMerge [
        # Powerlevel10k instant prompt - MUST be first (mkOrder 100)
        # This enables near-instant shell startup while loading continues in background
        (lib.mkOrder 100 ''
          # Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
          # Initialization code that may require console input (password prompts, [y/n]
          # confirmations, etc.) must go above this block; everything else may go below.
          if [[ -r "''${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-''${(%):-%n}.zsh" ]]; then
            source "''${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-''${(%):-%n}.zsh"
          fi
        '')

        # Early init before compinit (mkOrder 550)
        # Suppress oh-my-zsh warnings and direnv verbose output
        (lib.mkOrder 550 ''
          # Set Oh My Zsh installation directory
          # Required by Home Manager's programs.zsh.oh-my-zsh integration
          export ZSH="$HOME/.oh-my-zsh"

          # Silence oh-my-zsh warnings during initialization
          # Theme loads correctly via Nix symlinks after init completes
          ZSH_DISABLE_COMPFIX=true

          # Point to home directory for custom themes/plugins
          # This makes the Powerlevel10k symlink discoverable
          ZSH_CUSTOM="$HOME/.oh-my-zsh/custom"

          # Suppress direnv verbose loading messages
          export DIRENV_LOG_FORMAT=""
        '')

        # Noninteractive commands can use `direnv exec` after explicit approval.
        (lib.mkIf config.dev-config.direnv.enable (lib.mkOrder 600 ''
          if [[ -o interactive && -t 0 && -t 1 ]] && (( ''${+commands[direnv]} )); then
            if [[ ''${DEV_CONFIG_DIRENV_INSTANT:-0} == 1 ]]; then
              if (( ''${+commands[direnv-instant-pilot]} )); then
                # Project environments can replace PATH, but the hook still needs both binaries.
                typeset -g __dev_config_direnv_instant=$commands[direnv-instant-pilot]
                direnv-instant() {
                  DIRENV_INSTANT_DIRENV="${lib.getExe config.dev-config.direnv.package}" \
                    "$__dev_config_direnv_instant" "$@"
                }
                export DIRENV_INSTANT_USE_CACHE=0
                eval "$(direnv-instant hook zsh)"
              else
                print -u2 'DEV_CONFIG_DIRENV_INSTANT=1 requires the direnv-instant-pilot package.'
              fi
            else
              eval "$(direnv hook zsh)"
            fi
          fi
        ''))

        # Additional initialization (runs after compinit - default order ~1000)
        ''
          # Source Powerlevel10k configuration
          [[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh

          # Home Manager activation generates the mode-0600 AI key loader;
          # .zshenv sources it without any per-shell 1Password queries.
        ''

        # Non-login shells and later startup hooks need the same precedence;
        # .zshrc.local remains last so intentional local overrides still win.
        (lib.mkIf (config.dev-config.zsh.zshrcSource == null) (lib.mkOrder 1400 ''
          path=("$HOME/.local/bin" "$HOME/.nix-profile/bin" "/etc/profiles/per-user/$USER/bin" $path)
          typeset -U path
          export PATH
        ''))

        # Late init - source machine-specific config (mkOrder 1500)
        # This runs after everything else, allowing local overrides
        (lib.mkOrder 1500 ''
          # Source machine-specific configuration (gitignored)
          # Put custom aliases, PATH additions, or local settings in ~/.zshrc.local
          [ -f "$HOME/.zshrc.local" ] && source "$HOME/.zshrc.local"
        '')
      ];

      # Enable Oh My Zsh via Home Manager
      oh-my-zsh = {
        enable = true;
        theme = "powerlevel10k/powerlevel10k";
        plugins = [
          "git"
          # Note: zsh-autosuggestions handled by programs.zsh.autosuggestion above
        ];
      };
    };

    # Install Powerlevel10k theme via Nix
    home.packages = [
      pkgs.zsh-powerlevel10k
      pkgs.oh-my-zsh
      # zsh-autosuggestions already enabled via programs.zsh.autosuggestion
    ];

    # Install oh-my-zsh via Nix symlink
    # home-manager's programs.zsh.oh-my-zsh module expects oh-my-zsh to exist at ~/.oh-my-zsh
    # but doesn't install it - it only configures .zshrc to source it
    home.file.".oh-my-zsh" = {
      source = "${pkgs.oh-my-zsh}/share/oh-my-zsh";
      recursive = true; # Allow custom themes/plugins symlinks inside
    };

    # Symlink Powerlevel10k theme to Oh My Zsh custom themes directory
    # This makes it available for the theme = "powerlevel10k/powerlevel10k" setting
    home.file.".oh-my-zsh/custom/themes/powerlevel10k" = {
      source = "${pkgs.zsh-powerlevel10k}/share/zsh-powerlevel10k";
    };

    # Keep the custom plugin symlink for an explicitly selected legacy .zshrc
    # that lists zsh-autosuggestions in its Oh My Zsh plugins. Generated
    # .zshrc sources the Home Manager plugin directly.
    home.file.".oh-my-zsh/custom/plugins/zsh-autosuggestions" = {
      source = "${pkgs.zsh-autosuggestions}/share/zsh/plugins/zsh-autosuggestions";
    };

    # Symlink zsh configurations if sources are provided
    home.file.".zshrc" = lib.mkIf (config.dev-config.zsh.zshrcSource != null) {
      source = config.dev-config.zsh.zshrcSource;
    };

    home.file.".zprofile" = lib.mkIf (config.dev-config.zsh.zprofileSource != null) {
      source = config.dev-config.zsh.zprofileSource;
    };

    home.file.".p10k.zsh" = lib.mkIf (config.dev-config.zsh.p10kSource != null) {
      source = config.dev-config.zsh.p10kSource;
    };
  };
}

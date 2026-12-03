{
  config,
  pkgs,
  inputs,
  ...
}:

{
  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  programs.hyprlock.enable = true;

  programs.nix-ld.enable = true;

  programs.direnv.enable = true;

  programs.bash = {
    enable = true;
    interactiveShellInit = ''
      export HISTSIZE=100000
      export HISTFILESIZE=100000
    '';
  };

  programs.zsh = {
    enable = true;
    histSize = 100000;
  };

  programs.fzf = {
    keybindings = true;
    fuzzyCompletion = true;
  };

  # KDE Connect for phone integration
  programs.kdeconnect.enable = true;

  programs.gamemode = {
    enable = true;
    settings = {
      general = {
        softrealtime = "auto";
        renice = 15;
      };
      custom = {
        start = "${pkgs.libnotify}/bin/notify-send -a 'GameMode' -u low -i 'input-gaming' -t 3000 'GameMode Active' 'Performance optimizations engaged'";
        end = "${pkgs.libnotify}/bin/notify-send -a 'GameMode' -u low -i 'input-gaming' -t 3000 'GameMode Inactive' 'System profile restored'";
      };
    };
  };

  # Steam for gaming
  programs.steam = {
    enable = true;
    extraCompatPackages = [
      pkgs.proton-ge-bin
    ];
  };

  # Enable Wireshark and configure permissions
  programs.wireshark.enable = true;
  programs.wireshark.package = pkgs.wireshark;

  # Sunshine for streaming
  services.sunshine = {
    enable = true;
    autoStart = true;
    capSysAdmin = true; # Required for Wayland screen capture
    openFirewall = true; # Automatically opens the required streaming ports
  };

  services.tailscale.enable = true;

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [

    # -- Network --
    networkmanagerapplet

    # -- Audio --
    blueman # Bluetooth manager
    pavucontrol # This is the GUI to control specific apps
    pamixer # Helps with keybindings (optional but good)
    playerctl # Media key support for various apps

    # -- Essential Tools --
    nodejs # Node.js runtime
    glib # Provides gsettings for GTK themes
    kitty # Terminal (default for Hyprland, needed to start debugging)
    brightnessctl # Screen brightness control
    ddcutil # Control monitor settings like brightness, contrast, etc.
    libnotify # Notification library
    pwvucontrol # Pipewire volume control CLI
    input-remapper # Input remapping service
    pkgs.uv # Python package manager
    jq # Command-line JSON processor
    ffmpeg # For video processing and screen recording
    baobab # Disk usage analyzer
    wtype # CLI keyboard input tool
    rbw # CLI password manager
    pinentry-qt # Qt5 pinentry for rbw
    usbutils # For lsusb and other USB tools
    wlsunset # Automatic color temperature adjustment based on time of day
    overskride
    nixfmt
    nvd # Nix/NixOS package version diff tool
    clinfo # OpenCL device diagnostic tool
    # Double Commander file manager (wrapped with Qt5 Kvantum dark theme)
    (symlinkJoin {
      name = "doublecmd-wrapped";
      paths = [ doublecmd ];
      nativeBuildInputs = [ makeWrapper ];
      postBuild = ''
        rm -rf $out/bin
        mkdir -p $out/bin
        makeWrapper ${doublecmd}/bin/doublecmd $out/bin/doublecmd \
          --prefix QT_PLUGIN_PATH : "${libsForQt5.qtstyleplugin-kvantum}/${qt5.qtbase.qtPluginPrefix}" \
          --set QT_STYLE_OVERRIDE kvantum
      '';
    })
    meld # GUI diff and merge tool

    # -- Applications --
    stremio-linux-shell
    caprine-bin
    vscode
    antigravity-ide
    antigravity-cli
    qbittorrent
    google-chrome
    inputs.zen-browser.packages."${pkgs.stdenv.hostPlatform.system}".default
    inputs.playit-nixos-module.packages."${pkgs.stdenv.hostPlatform.system}".playit
    spotify
    pkgs.vesktop
    # Workaround for nixpkgs discord 1.0.171 missing localModulesRoot in build_info.json
    (discord.override {
      unwrappedDiscord = discord.unwrappedDiscord.overrideAttrs (old: {
        postInstall = (old.postInstall or "") + ''
          ${jq}/bin/jq --arg root "$out/opt/Discord/modules" \
            '. + { disableUpdater: true, localModulesRoot: $root }' \
            "$out/opt/Discord/resources/build_info.json" > "$out/opt/Discord/resources/build_info.json.tmp"
          mv "$out/opt/Discord/resources/build_info.json.tmp" "$out/opt/Discord/resources/build_info.json"
        '';
      });
    })
    qalculate-gtk
    texliveSmall
    teams-for-linux
    heroic
    protontricks
    onlyoffice-desktopeditors
    # szeretlek eszter

    (prismlauncher.override {
      jdks = [
        jdk8
        jdk17
        jdk21
        jdk25
      ];
    })

    # -- keyboard --
    (wvkbd.overrideAttrs (oldAttrs: {
      patches = (oldAttrs.patches or [ ]) ++ [
        ./patches/wvkbd-width.patch
      ];
    })) # On-screen keyboard with custom width support

    # -- Wallpapers & Screen Locking --
    hyprpaper # Wallpaper utility

    # -- File Management --
    file-roller # Archive manager GUI
    zip # CLI zip tool
    unzip # CLI unzip tool
    p7zip # CLI 7z tool
    unar # CLI unar tool

    # -- Screenshots / Clipboard --
    grim # Screenshot tool
    slurp # Select area for screenshot
    cliphist # Clipboard manager backend
    wl-clipboard # Clipboard manager

    # -- Task Management --
    btop # The cool terminal one
    mission-center # The Windows-style GUI one

    # -- Headset Control --
    hidapi # HID access library (needed for HyperX Cloud II Wireless script)

    # -- System Utilities --
    kdePackages.plasma-browser-integration
    kdePackages.qtimageformats # Enables WebP support for Quickshell QML
    kdePackages.breeze # Provides BreezeDark.colors so KDE Connect and Qt apps render dark mode
    kdePackages.qtdeclarative
  ];

  programs.bash.shellAliases = {
    mc-sv = "/home/doni/nixos-config/scripts/Minecraft/mc-server.sh";
  };

}

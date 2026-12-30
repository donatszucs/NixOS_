{ pkgs, ... }:

{
  imports = [ ./theme.nix ];

  home.username = "doni";
  home.homeDirectory = "/home/doni";

  # Must match the initial Home Manager release for this state.
  home.stateVersion = "25.11";

  programs.home-manager.enable = true;

  home.packages = with pkgs; [
  ];

  home.sessionVariables = {
    HYPRCURSOR_THEME = "Bibata-Modern-Ice";
    HYPRCURSOR_SIZE = 24;

    XCURSOR_THEME = "Bibata-Modern-Ice";
    XCURSOR_SIZE = 24;

    QSG_RHI_BACKEND = "vulkan";
    MOZ_ENABLE_WAYLAND = "1";

    NIXOS_OZONE_WL = "1";
  };

  home.pointerCursor = {
    enable = true;
    name = "Bibata-Modern-Ice";
    package = pkgs.bibata-cursors;
    size = 24;
    gtk.enable = true;
    x11.enable = true;
    hyprcursor.enable = true;
  };
}

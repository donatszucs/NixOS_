{
  config,
  pkgs,
  lib,
  ...
}:

let
  theme = builtins.fromJSON (builtins.readFile ./theme.json);

  stripHash = hex: lib.removePrefix "#" hex;
  hexDigits = {
    "0" = 0;
    "1" = 1;
    "2" = 2;
    "3" = 3;
    "4" = 4;
    "5" = 5;
    "6" = 6;
    "7" = 7;
    "8" = 8;
    "9" = 9;
    "a" = 10;
    "b" = 11;
    "c" = 12;
    "d" = 13;
    "e" = 14;
    "f" = 15;
  };
  hexByte =
    s:
    let
      lower = lib.toLower s;
    in
    16 * hexDigits.${builtins.substring 0 1 lower} + hexDigits.${builtins.substring 1 1 lower};
  hexToRgb =
    sep: hex:
    let
      raw = stripHash hex;
    in
    lib.concatStringsSep sep [
      (toString (hexByte (builtins.substring 0 2 raw)))
      (toString (hexByte (builtins.substring 2 2 raw)))
      (toString (hexByte (builtins.substring 4 2 raw)))
    ];
  argb = alpha: hex: "#${alpha}${stripHash hex}";
  hyprRgba = alpha: hex: "rgba(${stripHash hex}${alpha})";
  lockRgba = alpha: hex: "rgba(${hexToRgb ", " hex}, ${alpha})";
  rgb = hex: hexToRgb "," hex;

  oxocarbonGtkCss = ''
    @define-color accent_color ${theme.accent};
    @define-color accent_bg_color ${theme.accent};
    @define-color accent_fg_color ${theme.bg};
    @define-color window_bg_color ${theme.surface};
    @define-color window_fg_color ${theme.text};
    @define-color view_bg_color ${theme.bg};
    @define-color view_fg_color ${theme.text};
    @define-color headerbar_bg_color ${theme.bg};
    @define-color headerbar_fg_color ${theme.text};
    @define-color headerbar_border_color ${theme.border};
    @define-color headerbar_backdrop_color ${theme.bg};
    @define-color sidebar_bg_color ${theme.bg};
    @define-color sidebar_fg_color ${theme.text};
    @define-color sidebar_backdrop_color ${theme.bg};
    @define-color sidebar_border_color ${theme.card};
    @define-color secondary_sidebar_bg_color ${theme.surface};
    @define-color secondary_sidebar_fg_color ${theme.textSecondary};
    @define-color card_bg_color ${theme.card};
    @define-color card_fg_color ${theme.text};
    @define-color dialog_bg_color ${theme.dialog};
    @define-color dialog_fg_color ${theme.text};
    @define-color popover_bg_color ${theme.card};
    @define-color popover_fg_color ${theme.text};
    @define-color thumbnail_bg_color ${theme.card};
    @define-color thumbnail_fg_color ${theme.text};
    @define-color shade_color rgba(0, 0, 0, 0.45);
    @define-color scrollbar_outline_color rgba(0, 0, 0, 0.5);
    @define-color destructive_color ${theme.red};
    @define-color destructive_bg_color ${theme.red};
    @define-color destructive_fg_color ${theme.bg};
    @define-color error_color ${theme.red};
    @define-color error_bg_color ${theme.red};
    @define-color error_fg_color ${theme.bg};
    @define-color success_color ${theme.green};
    @define-color success_bg_color ${theme.green};
    @define-color success_fg_color ${theme.bg};
    @define-color warning_color ${theme.warning};
    @define-color warning_bg_color ${theme.warning};
    @define-color warning_fg_color ${theme.bg};
  '';

  mkQtctColorScheme =
    includeAccent:
    let
      roleList = colors: lib.concatStringsSep ", " colors;
      suffix = role: lib.optional includeAccent role;
      active = [
        (argb "ff" theme.text)
        (argb "ff" theme.card)
        (argb "ff" theme.border)
        (argb "ff" theme.cardHover)
        (argb "ff" theme.bg)
        (argb "ff" theme.border)
        (argb "ff" theme.text)
        (argb "ff" theme.textBright)
        (argb "ff" theme.text)
        (argb "ff" theme.bg)
        (argb "ff" theme.surface)
        (argb "ff" theme.shadow)
        (argb "ff" theme.accent)
        (argb "ff" theme.bg)
        (argb "ff" theme.accent2)
        (argb "ff" theme.pink)
        (argb "ff" theme.surfaceAlt)
        (argb "ff" theme.bg)
        (argb "ff" theme.card)
        (argb "ff" theme.text)
        (argb "ff" theme.muted)
      ]
      ++ suffix (argb "ff" theme.accent);
      disabled = [
        (argb "ff" theme.muted)
        (argb "ff" theme.card)
        (argb "ff" theme.border)
        (argb "ff" theme.cardHover)
        (argb "ff" theme.bg)
        (argb "ff" theme.border)
        (argb "ff" theme.muted)
        (argb "ff" theme.textBright)
        (argb "ff" theme.muted)
        (argb "ff" theme.bg)
        (argb "ff" theme.surface)
        (argb "ff" theme.shadow)
        (argb "ff" theme.border)
        (argb "ff" theme.muted)
        (argb "ff" theme.accent2)
        (argb "ff" theme.pink)
        (argb "ff" theme.surfaceAlt)
        (argb "ff" theme.bg)
        (argb "ff" theme.card)
        (argb "ff" theme.muted)
        (argb "ff" theme.mutedDark)
      ]
      ++ suffix (argb "ff" theme.muted);
      inactive = [
        (argb "ff" theme.text)
        (argb "ff" theme.card)
        (argb "ff" theme.border)
        (argb "ff" theme.cardHover)
        (argb "ff" theme.bg)
        (argb "ff" theme.border)
        (argb "ff" theme.text)
        (argb "ff" theme.textBright)
        (argb "ff" theme.text)
        (argb "ff" theme.bg)
        (argb "ff" theme.surface)
        (argb "ff" theme.shadow)
        (argb "ff" theme.border)
        (argb "ff" theme.text)
        (argb "ff" theme.accent2)
        (argb "ff" theme.pink)
        (argb "ff" theme.surfaceAlt)
        (argb "ff" theme.bg)
        (argb "ff" theme.card)
        (argb "ff" theme.text)
        (argb "ff" theme.muted)
      ]
      ++ suffix (argb "ff" theme.border);
    in
    ''
      [ColorScheme]
      active_colors=${roleList active}
      disabled_colors=${roleList disabled}
      inactive_colors=${roleList inactive}
    '';

  kdeSectionColors = ''
    DecorationFocus=${rgb theme.accent}
    DecorationHover=${rgb theme.accent}
    ForegroundActive=${rgb theme.accent2}
    ForegroundInactive=${rgb theme.muted}
    ForegroundLink=${rgb theme.accent2}
    ForegroundNegative=${rgb theme.red}
    ForegroundNeutral=${rgb theme.warning}
    ForegroundNormal=${rgb theme.text}
    ForegroundPositive=${rgb theme.green}
    ForegroundVisited=${rgb theme.pink}
  '';

  kdeColorSections = ''
    [ColorEffects:Disabled]
    Color=${rgb theme.border}
    ColorAmount=0
    ColorEffect=0
    ContrastAmount=0.65
    ContrastEffect=1
    IntensityAmount=0.1
    IntensityEffect=2

    [ColorEffects:Inactive]
    ChangeSelectionColor=true
    Color=${rgb theme.bg}
    ColorAmount=0.025
    ColorEffect=2
    ContrastAmount=0.1
    ContrastEffect=2
    Enable=false
    IntensityAmount=0
    IntensityEffect=0

    [Colors:Button]
    BackgroundAlternate=${rgb theme.border}
    BackgroundNormal=${rgb theme.card}
    ${kdeSectionColors}
    [Colors:Complementary]
    BackgroundAlternate=${rgb theme.surface}
    BackgroundNormal=${rgb theme.bg}
    ${kdeSectionColors}
    [Colors:Header]
    BackgroundAlternate=${rgb theme.surface}
    BackgroundNormal=${rgb theme.bg}
    ${kdeSectionColors}
    [Colors:Header][Inactive]
    BackgroundAlternate=${rgb theme.bg}
    BackgroundNormal=${rgb theme.bg}
    DecorationFocus=${rgb theme.accent}
    DecorationHover=${rgb theme.accent}
    ForegroundActive=${rgb theme.accent2}
    ForegroundInactive=${rgb theme.muted}
    ForegroundLink=${rgb theme.accent2}
    ForegroundNegative=${rgb theme.red}
    ForegroundNeutral=${rgb theme.warning}
    ForegroundNormal=${rgb theme.textSecondary}
    ForegroundPositive=${rgb theme.green}
    ForegroundVisited=${rgb theme.pink}

    [Colors:Selection]
    BackgroundAlternate=${rgb theme.accent}
    BackgroundNormal=${rgb theme.accent}
    DecorationFocus=${rgb theme.accent}
    DecorationHover=${rgb theme.accent2}
    ForegroundActive=${rgb theme.bg}
    ForegroundInactive=${rgb theme.bg}
    ForegroundLink=${rgb theme.bg}
    ForegroundNegative=${rgb theme.red}
    ForegroundNeutral=${rgb theme.warning}
    ForegroundNormal=${rgb theme.bg}
    ForegroundPositive=${rgb theme.green}
    ForegroundVisited=${rgb theme.pink}

    [Colors:Tooltip]
    BackgroundAlternate=${rgb theme.surface}
    BackgroundNormal=${rgb theme.card}
    ${kdeSectionColors}
    [Colors:View]
    BackgroundAlternate=${rgb theme.surface}
    BackgroundNormal=${rgb theme.bg}
    ${kdeSectionColors}
    [Colors:Window]
    BackgroundAlternate=${rgb theme.card}
    BackgroundNormal=${rgb theme.surface}
    ${kdeSectionColors}
    [WM]
    activeBackground=${rgb theme.bg}
    activeBlend=${rgb theme.accent}
    activeForeground=${rgb theme.text}
    inactiveBackground=${rgb theme.bg}
    inactiveBlend=${rgb theme.border}
    inactiveForeground=${rgb theme.muted}
  '';

  kdeGlobalsText = ''
    ${kdeColorSections}
    [General]
    ColorScheme=${theme.name}
    Name=${theme.name}

    [KDE]
    widgetStyle=Darkly
    SingleClick=false

    [Icons]
    Theme=Papirus-Dark
  '';

  quickshellThemeJson = builtins.toJSON {
    paper = argb theme.textAlpha theme.text;
    ink = theme.bg;
    accent = theme.accent;
    green = theme.green;
    red = theme.red;
    blue = theme.accent2;
    yellow = theme.yellow;
  };

  kittyThemeConf = ''
    foreground           ${theme.text}
    background           ${theme.bg}
    selection_foreground ${theme.bg}
    selection_background ${theme.accent}
    cursor               ${theme.accent}
    cursor_text_color    ${theme.bg}
    active_tab_foreground    ${theme.bg}
    active_tab_background    ${theme.accent}
    inactive_tab_foreground  ${theme.textSecondary}
    inactive_tab_background  ${theme.card}
    color0  ${theme.card}
    color8  ${theme.mutedDark}
    color1  ${theme.red}
    color9  ${theme.pink}
    color2  ${theme.green}
    color10 ${theme.green}
    color3  ${theme.yellow}
    color11 ${theme.yellow}
    color4  ${theme.accent2}
    color12 ${theme.blue}
    color5  ${theme.accent}
    color13 ${theme.accent}
    color6  ${theme.teal}
    color14 ${theme.tealBright}
    color7  ${theme.textSecondary}
    color15 ${theme.textBright}
    url_color ${theme.accent2}
  '';

  hyprlandThemeLua = ''
    return {
        active_border = { "${hyprRgba "ee" theme.accent}", "${hyprRgba "ee" theme.accent2}" },
        inactive_border = "${hyprRgba "aa" theme.border}",
        shadow = "${hyprRgba "ee" theme.shadow}",
    }
  '';

  hyprlockThemeConf = ''
    $theme_clock = ${lockRgba "0.95" theme.text}
    $theme_date = ${lockRgba "0.9" theme.accent}
    $theme_outer = ${lockRgba "0.7" theme.accent}
    $theme_inner = ${lockRgba "0.85" theme.bg}
    $theme_text = ${lockRgba "1.0" theme.text}
    $theme_check = ${lockRgba "1.0" theme.accent2}
    $theme_fail = ${lockRgba "1.0" theme.red}
    $theme_placeholder = ##${stripHash theme.accent}
  '';
in
{
  gtk = {
    enable = true;
    colorScheme = "dark";
    theme = {
      name = "adw-gtk3-dark";
      package = pkgs.adw-gtk3;
    };
    iconTheme = {
      name = "Papirus-Dark";
      package = pkgs.papirus-icon-theme.override { color = theme.iconColor; };
    };
    gtk3.extraCss = oxocarbonGtkCss;
    gtk4.theme = null;
    gtk4.extraCss = oxocarbonGtkCss;
  };

  qt = {
    enable = true;
    platformTheme.name = "qtct";
    # Darkly supports Qt6 only; keep Breeze for Qt5 via qt5ctSettings.
    style.package = [
      pkgs.darkly
      pkgs.kdePackages.breeze.qt5
    ];
    qt6ctSettings = {
      Appearance = {
        style = "Darkly";
        color_scheme_path = "${config.xdg.configHome}/qt6ct/colors/oxocarbon.conf";
        custom_palette = true;
        icon_theme = "Papirus-Dark";
        standard_dialogs = "xdgdesktopportal";
      };
      Fonts = {
        fixed = ''"RobotoMono Nerd Font Mono,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"'';
        general = ''"Noto Sans,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"'';
      };
    };
    qt5ctSettings = {
      Appearance = {
        style = "Breeze";
        color_scheme_path = "${config.xdg.configHome}/qt5ct/colors/oxocarbon.conf";
        custom_palette = true;
        icon_theme = "Papirus-Dark";
        standard_dialogs = "xdgdesktopportal";
      };
      Fonts = {
        fixed = ''"RobotoMono Nerd Font Mono,10,-1,5,50,0,0,0,0,0"'';
        general = ''"Noto Sans,10,-1,5,50,0,0,0,0,0"'';
      };
    };
  };

  xdg.configFile."qt5ct/colors/oxocarbon.conf".text = mkQtctColorScheme false;
  xdg.configFile."qt6ct/colors/oxocarbon.conf".text = mkQtctColorScheme true;
  xdg.configFile."theme/colors.json".text = quickshellThemeJson;
  xdg.configFile."theme/kitty.conf".text = kittyThemeConf;
  xdg.configFile."theme/hyprland.lua".text = hyprlandThemeLua;
  xdg.configFile."theme/hyprlock.conf".text = hyprlockThemeConf;
  xdg.dataFile."color-schemes/${theme.name}.colors".text = ''
    ${kdeColorSections}
    [General]
    Name=${theme.name}
  '';

  home.file.".config/kdeglobals".text = kdeGlobalsText;

  # KDE apps read kdedefaults/kdeglobals as an override layer over kdeglobals.
  home.file.".config/kdedefaults/kdeglobals".text = kdeGlobalsText;

  home.file.".config/xsettingsd/xsettingsd.conf".text = ''
    Net/ThemeName "adw-gtk3-dark"
    Net/IconThemeName "Papirus-Dark"
    Gtk/CursorThemeName "${config.home.pointerCursor.name}"
    Gtk/CursorThemeSize ${toString config.home.pointerCursor.size}
    Net/EnableEventSounds 1
    EnableInputFeedbackSounds 0
    Xft/Antialias 1
    Xft/Hinting 1
    Xft/HintStyle "hintslight"
    Xft/RGBA "rgb"
  '';
}

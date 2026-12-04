# Save editor for Warhammer 40,000: Chaos Gate - Daemonhunters.  It unlocks
# Dreadnought missions, advanced classes, the Gladius frigate, and the infinite
# campaign.  It leaves currencies, items, and XP alone.
#
# Only the native Fyne GUI is built.  Upstream also ships a browser WASM build
# and a webview launcher under cmd/launcher.  The launcher downloads the WASM
# app from GitHub Pages at run time and needs webkit2gtk, so it is skipped.
{
  buildGoModule,
  copyDesktopItems,
  fetchFromGitHub,
  lib,
  libGL,
  libX11,
  libXcursor,
  libXext,
  libXi,
  libXinerama,
  libXrandr,
  libXxf86vm,
  makeDesktopItem,
  pkg-config,
}:
buildGoModule (finalAttrs: {
  pname = "chaos-gate-unlocker";
  version = "1.0.0.58";

  src = fetchFromGitHub {
    owner = "imsgit";
    repo = "chaos-gate-unlocker";
    tag = "v${finalAttrs.version}";
    hash = "sha256-uM65nMvWau+06pS9j0PP4/Sk+l9M8r4Ouv2bl2jjw+0=";
  };

  vendorHash = "sha256-YjhU+lzAWag8TjC50ftHBUcutZa5f2GSWwQcdRoe05A=";

  subPackages = [ "." ];

  # These match upstream build/build_native.sh.
  tags = [
    "no_emoji"
    "x11"
  ];

  # The version variables match upstream build/build_wasm.sh.  The About tab
  # shows them.
  ldflags = [
    "-s"
    "-w"
    "-X main.appVersion=1.0.0"
    "-X main.appBuild=58"
  ];

  nativeBuildInputs = [
    copyDesktopItems
    pkg-config
  ];

  buildInputs = [
    libGL
    libX11
    libXcursor
    libXext
    libXi
    libXinerama
    libXrandr
    libXxf86vm
  ];

  desktopItems = [
    (makeDesktopItem {
      name = "chaos-gate-unlocker";
      exec = "chaos-gate-unlocker";
      icon = "chaos-gate-unlocker";
      desktopName = "Chaos Gate Unlocker";
      comment = finalAttrs.meta.description;
      categories = [
        "Game"
        "Utility"
      ];
    })
  ];

  postInstall = ''
    install -Dm644 Icon.png \
      $out/share/icons/hicolor/256x256/apps/chaos-gate-unlocker.png
  '';

  meta = {
    description =
      "Save editor for Warhammer 40,000: Chaos Gate - Daemonhunters";
    homepage = "https://github.com/imsgit/chaos-gate-unlocker";
    # The repository has no LICENSE file.
    license = lib.licenses.unfree;
    mainProgram = "chaos-gate-unlocker";
    platforms = lib.platforms.linux;
  };
})

################################################################################
# Stop Signal Desktop from expiring itself, and give it a working macOS icon.
#
# Signal refuses to send messages once a build is older than its expiry window,
# which is 30 days for a build it cannot auto-update -- and a Nix-installed app
# can never auto-update itself.  nixpkgs already patches that window to a flat
# 90 days; this goes the rest of the way and neutralises the check, so a working
# install keeps working until we choose to bump it.
#
# `hasBuildExpired` is the single predicate behind the lockout.  It also refuses
# to trust an expiry set too far in the future, so pushing the timestamp out
# instead would report the build as expired rather than extend it.
#
# This appends to `postPatch` rather than `patches` because `pnpmDeps` inherits
# `patches` into its fixed-output derivation, and leaving that alone avoids
# disturbing its pinned hash.
################################################################################
final: prev: {
  signal-desktop = prev.signal-desktop.overrideAttrs (old: {
    postPatch = (old.postPatch or "") + ''
      substituteInPlace ts/util/buildExpiration.std.ts \
        --replace-fail \
          '}: HasBuildExpiredOptionsType): boolean {' \
          '}: HasBuildExpiredOptionsType): boolean { return false;'
    '';

    nativeBuildInputs =
      old.nativeBuildInputs
      ++ final.lib.optionals final.stdenv.hostPlatform.isDarwin [
        final.libicns
      ];

    # The stock icon is a gray box on macOS 15.  nixpkgs compiles upstream's
    # Icon Composer bundle with a reimplementation of Apple's actool.  Its
    # fallback bitmaps come out grayscale.  macOS 15 cannot draw the layered
    # icon and shows those bitmaps.  Apple's own tool writes them in color.
    # Checked against actool 2.2.4 and Signal 8.36.0 on macOS 15.5.
    #
    # Replacing the icns alone is not enough.  macOS prefers the catalog
    # whenever one exists.  CFBundleIconName stays in Info.plist.  With no
    # catalog macOS falls back to CFBundleIconFile.
    #
    # The PNGs are upstream's Linux icons.  That makes the icon round.
    postInstall =
      (old.postInstall or "")
      + final.lib.optionalString final.stdenv.hostPlatform.isDarwin ''
        resources="$out/Applications/Signal.app/Contents/Resources"
        rm "$resources/Assets.car" "$resources/icon.icns"
        # png2icns rejects the 24 and 64 pixel files.
        png2icns "$resources/icon.icns" \
          build/icons/png/{16x16,32x32,48x48,128x128}.png \
          build/icons/png/{256x256,512x512,1024x1024}.png
      '';
  });
}

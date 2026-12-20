################################################################################
# Provide fonts that are known to work with btop, and provide btop itself.
################################################################################
{ lib, pkgs, ... }: {
  fonts.packages = [
    pkgs.source-code-pro
    # This is a recommended font, but Source Code Pro works too.
    pkgs.nerd-fonts.terminess-ttf
  ];
  environment.systemPackages = [
    # The wrapper wins the bin/btop collision.  The real package stays for its
    # man page and themes.
    (lib.hiPrio (pkgs.callPackage ../derivations/btop/default.nix { }))
    pkgs.btop
  ];
  # The wrapper reads TERM_PROGRAM to pick a color depth, and sudo drops it by
  # default.  env_check keeps it unless the value has a percent or slash in it.
  security.sudo.extraConfig = ''
    Defaults env_check += "TERM_PROGRAM"
  '';
}

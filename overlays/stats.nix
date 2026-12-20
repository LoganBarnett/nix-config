################################################################################
# stats overlay to use version and hash from static.nix.
#
# Stats (exelban/stats) is the menu bar system monitor.  Upstream releases
# every few weeks and the stable nixpkgs branch this flake tracks never picks
# those up, so the version is pinned here and bumped with scripts/stats-update.
#
# The build recipe is nixpkgs' own.  A pin that matches the nixpkgs version
# comes from the binary cache.  Any other version compiles Swift locally.
################################################################################
final: prev:
if !prev.stdenv.hostPlatform.isDarwin then
  { }
else
  let
    statics = (import ../static.nix).stats;
    inherit (statics) version hash;
  in
  {
    stats = prev.stats.overrideAttrs (_: {
      inherit version;
      src = final.fetchFromGitHub {
        owner = "exelban";
        repo = "stats";
        tag = "v${version}";
        inherit hash;
      };
    });
  }

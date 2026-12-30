################################################################################
# Secrets common to every host.  hodix lays out agenix-rekey from the hodon's
# facts: the master identity, the host keys, and where each kind of file sits
# under secrets/.  What remains here is what hodix does not know about.
#
# To decrypt a secret by hand, use `rage --decrypt <file>.age` with the master
# identity at secrets/master.age.
################################################################################
{
  flake-inputs,
  pkgs,
  ...
}:
{
  nixpkgs.overlays = [
    flake-inputs.agenix.overlays.default
    # This lets us include the agenix-rekey package.
    flake-inputs.agenix-rekey.overlays.default
  ];

  # Don't set a custom path - let agenix manage it in /run/agenix.  Setting a
  # custom path in /etc/nix conflicts with nix-darwin's environment.etc
  # management, which causes nix-darwin to rename the file with a
  # .before-nix-darwin suffix.
  age.secrets.builder-key-blue.generator.script = "ssh-ed25519-with-pub";
  age.secrets.builder-key-green.generator.script = "ssh-ed25519-with-pub";

  # If you're here because you can't find /run/agenix, you're probably on
  # darwin/macOS and you don't have any host keys in /etc/ssh.  `agenix
  # generate` mints the key for a host in the facts.  Copy it into place by
  # running `nix-host-key-install` on the host in question, with this
  # repository in place (which you have to have cloned to make the executable
  # available anyways).  Then you should find a /run/agenix.
  #
  # This value is left to help me find it again when I forget all of this again.
  age.secretsDir = "/run/agenix";

  imports = [
    # Runs a derivation from this repository, so it cannot move out with the
    # rest.
    ../agenix/agenix-rekey-generator-mosquitto-password-file.nix
  ];
  environment.systemPackages = [
    # This should remain out because agenix-rekey brings in a replacement
    # agenix.
    # flake-inputs.agenix.packages.${system}.default
    pkgs.agenix-rekey
    # Rage is a Rust based Age that claims a more consistent CLI API.
    pkgs.rage
  ];
}

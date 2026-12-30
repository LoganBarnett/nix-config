{
  config,
  flake-inputs,
  pkgs,
  system,
  ...
}:
let
  emacs-unfreeze = pkgs.callPackage ../derivations/emacs-unfreeze.nix { };
  flac2alac = pkgs.callPackage ../derivations/flac2alac.nix { };
  gif2mp4 = pkgs.callPackage ../derivations/gif2mp4.nix { };
  gpg-dev-signing-key-setup =
    pkgs.callPackage ../derivations/gpg-dev-signing-key-setup.nix
      { };
  git-outstanding-repos =
    pkgs.callPackage ../derivations/git-outstanding-repos.nix
      { };
  git-tidy = pkgs.callPackage ../derivations/git-tidy/default.nix { };
  host-key-capture =
    pkgs.callPackage ../derivations/host-key-capture/default.nix
      {
        # The system's Nix, so the script does not pull a second implementation
        # onto its PATH.
        nix = config.nix.package;
      };
  host-wait = pkgs.callPackage ../derivations/host-wait.nix { };
  image-create = pkgs.callPackage ../derivations/image-create.nix { };
  nix-direnv-add-envrc =
    pkgs.callPackage ../derivations/nix-direnv-add-envrc.nix
      { };
  nix-host-key-install =
    pkgs.callPackage ../derivations/nix-host-key-install.nix
      { };
  nix-host-new = pkgs.callPackage ../derivations/nix-host-new.nix {
    # The system's Nix, so the script does not pull a second implementation
    # onto its PATH.
    nix = config.nix.package;
  };
  postgres-nixpkgs-upgrade =
    pkgs.callPackage ../derivations/postgres-nixpkgs-upgrade/default.nix
      {
        # The system's Nix, so the script does not pull a second implementation
        # onto its PATH.
        nix = config.nix.package;
      };
  remote-deploy = pkgs.callPackage ../derivations/remote-deploy.nix { };
  secret-server-token-get =
    pkgs.callPackage ../derivations/secret-server-token-get.nix
      { };
  webp2png = pkgs.callPackage ../derivations/webp2png.nix { };
in
{
  imports = [
    ../nixos-modules/git-config.nix
  ];
  environment.systemPackages = [
    # Gives us diff --color support via GNU diff.
    pkgs.diffutils
    # Just loads and unloads environment variables based on directory. Really
    # useful with nix to declare local dependencies for a project, and see them
    # auto loaded when entering the directory. See the local shell configuration
    # for how direnv is hooked up.
    #
    # See more at https://nixos.wiki/wiki/Development_environment_with_nix-shell
    pkgs.direnv
    # git manages my code. Comes with MacOS but no reason to use a dated
    # version.
    pkgs.git
    # A command runner / task tool that reads a Justfile in the project root.
    pkgs.just
    # CLI tool for interacting with Gitea servers.
    pkgs.tea
    # A spell checker.
    pkgs.ispell
    # IBM font that looks good outside of source code contexts.
    pkgs.ibm-plex
    # A good mono-spaced font that is largely sans-serif, but uses serifs to
    # disambuguate.
    pkgs.source-code-pro
    # Check whether each NixOS/nix-darwin host's active generation matches
    # what the flake would deploy.  Useful for rolling out changes piecemeal
    # and confirming every host has applied the latest config.
    flake-inputs.flake-sync-status.packages.${system}.default
    # Send SIGUSR2 to a frozen Emacs process to unfreeze it.
    emacs-unfreeze
    # Batch-convert FLAC audio files to ALAC/M4A.
    flac2alac
    # Convert an animated GIF to an MP4.
    gif2mp4
    # Create or recreate the GPG signing subkey for headless development hosts.
    gpg-dev-signing-key-setup
    # Report git repositories with unstaged changes or unpushed commits.
    git-outstanding-repos
    # Delete local branches whose changes already landed on a base branch,
    # including squash and rebase merges that leave no ancestry link.  Clean
    # worktrees of those branches are removed as well.
    git-tidy
    # Capture the SSH host key of an installed host into the secrets store.
    host-key-capture
    # Poll a host with ping until it responds.
    host-wait
    # Build a Raspberry Pi disk image for a named host.
    image-create
    # Initialize a nix-direnv .envrc and flake.nix in a new project.
    nix-direnv-add-envrc
    # Install the host SSH key from the secrets store via rage.
    nix-host-key-install
    # Provision a new host's SSH host key and rekey its secrets, before the
    # host exists.
    nix-host-new
    # Bring a host's PostgreSQL cluster up to date after a nixpkgs upgrade.
    postgres-nixpkgs-upgrade
    # Break-glass deploy: rsync the flake to a host and run nixos-rebuild
    # switch there.  proton-deploy is the normal path.
    remote-deploy
    # Obtain an OAuth2 bearer token from a Secret Server instance.
    secret-server-token-get
    # Convert a WebP image to PNG.
    webp2png
  ];
}

{ lib, pkgs, ... }:
{
  # pinentry-curses needs GPG_TTY to know which terminal to use.  pinentry_mac
  # doesn't need this (it uses a GUI dialog), but setting it is harmless there.
  programs.zsh.initContent = ''
    export GPG_TTY="$(tty)"
  '';
  services.gpg-agent = {
    enable = true;
    enableZshIntegration = true;
    defaultCacheTtl = 3600;
    # Effectively permanent cache for automation that needs persistent access.
    # Expect a reboot long before this year-long TTL would expire naturally.
    # TODO: Move this to the M-C* host only, since it's only relevant there.
    maxCacheTtl = 34560000;
    # home-manager does not auto-detect the platform for pinentry, so we
    # select the native macOS dialog on Darwin and fall back to the generic
    # curses interface elsewhere.
    pinentry.package =
      if pkgs.stdenv.hostPlatform.isDarwin then
        pkgs.pinentry_mac
      else
        pkgs.pinentry-curses;
    extraConfig = ''
      allow-emacs-pinentry
      allow-loopback-pinentry
    '';
  };
  # home-manager's launchd job for gpg-agent cannot start on macOS.  It runs
  # `gpg-agent --supervised`.  That mode needs its sockets passed the systemd
  # way and launchd does not pass them so.  gpg starts its own agent on first
  # use.  These open pull requests track the fix:
  # 1. https://github.com/nix-community/home-manager/pull/5901
  # 2. https://github.com/nix-community/home-manager/pull/8545
  launchd.agents.gpg-agent.enable = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin (
    lib.mkForce false
  );
}

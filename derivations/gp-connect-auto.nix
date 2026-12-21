{
  bash,
  coreutils,
  expect,
  gawk,
  gnugrep,
  gnused,
  gpclient,
  lib,
  nettools,
  oath-toolkit,
  openconnect,
  python3,
  vpnc-script-macos,
  writeShellApplication,
  configFile ? "/etc/globalprotect-auto/config.json",
  # Files holding the VPN password and the base32 TOTP seed, e.g. agenix
  # secret paths.  Required; the throw defaults keep callPackage working and
  # only fire if the package is built without an override.
  passwordFile ? throw "gp-connect-auto: passwordFile must be set via override",
  totpSeedFile ? throw "gp-connect-auto: totpSeedFile must be set via override",
  ...
}:

let
  # Python with Playwright
  pythonWithPlaywright = python3.withPackages (
    ps: with ps; [
      playwright
    ]
  );

  # Python scripts as separate files in the package.
  authScript = builtins.readFile ../scripts/gp-auth-headless;
  ptyScript = builtins.readFile ../scripts/gp-connect-pty;
  # New: cookie-only driver for the --as-gateway flow.  See
  # docs/gpauth-root-restriction.org and upstream issue
  # yuezk/GlobalProtect-openconnect#572 for why this path exists.
  cookieScript = builtins.readFile ../scripts/gp-auth-cookie;

  name = "gp-connect-auto";
in
writeShellApplication {
  inherit name;

  runtimeInputs = [
    bash
    coreutils
    expect
    gawk
    gnugrep
    gnused
    gpclient
    nettools
    oath-toolkit
    pythonWithPlaywright
  ];

  # The bash script with embedded Python script
  text = ''
    # gp-connect-auto is invoked via sudo, which strips env by default, so
    # GP_AUTO_CONFIG would not survive the user-shell -> root transition
    # without help.  Default to configFile here; if the user explicitly
    # preserved an override (sudo --preserve-env=GP_AUTO_CONFIG ...) the
    # ''${VAR:=...} form keeps it.  gpclient and the vpnc-script-macos it
    # spawns inherit the resulting value.
    : "''${GP_AUTO_CONFIG:=${configFile}}"
    export GP_AUTO_CONFIG

    # Credential file paths are assigned outright, never defaulted from the
    # environment.  The sudoers rule grants SETENV, so honoring a
    # caller-supplied path would let the caller have root read any file.
    GP_PASSWORD_FILE=${lib.escapeShellArg (toString passwordFile)}
    GP_TOTP_SEED_FILE=${lib.escapeShellArg (toString totpSeedFile)}

    # Install Playwright browsers on first run (in user's home directory)
    if [ ! -d "$HOME/.cache/ms-playwright" ]; then
      echo "Installing Playwright browsers (first run only)..."
      ${pythonWithPlaywright}/bin/playwright install chromium
    fi

    # Make Python scripts available for this session as temp files -- they
    # are only needed while gp-connect-auto runs and can be safely deleted
    # on exit.
    #
    # The vpnc-script is a Nix derivation referenced by store path so that
    # darwin-rebuild switch updates it immediately without needing a daemon
    # restart or VPN reconnect.
    AUTH_SCRIPT=$(mktemp)
    PTY_SCRIPT=$(mktemp)
    COOKIE_SCRIPT=$(mktemp)
    cat > "$AUTH_SCRIPT" << 'AUTH_EOF'
    ${authScript}
    AUTH_EOF
    cat > "$PTY_SCRIPT" << 'PTY_EOF'
    ${ptyScript}
    PTY_EOF
    cat > "$COOKIE_SCRIPT" << 'COOKIE_EOF'
    ${cookieScript}
    COOKIE_EOF
    chmod +x "$AUTH_SCRIPT" "$PTY_SCRIPT" "$COOKIE_SCRIPT"
    export GP_VPNC_SCRIPT="${vpnc-script-macos}/bin/vpnc-script-macos"

    # Create wrappers for the Python scripts
    # shellcheck disable=SC2329  # Function invoked indirectly from gp-connect-pty.py
    gp-auth-headless.py() {
      ${pythonWithPlaywright}/bin/python3 "$AUTH_SCRIPT" "$@"
    }
    gp-connect-pty.py() {
      ${pythonWithPlaywright}/bin/python3 "$PTY_SCRIPT" "$@"
    }
    gp-auth-cookie.py() {
      ${pythonWithPlaywright}/bin/python3 "$COOKIE_SCRIPT" "$@"
    }
    export -f gp-auth-headless.py
    export -f gp-connect-pty.py
    export -f gp-auth-cookie.py

    # Clean up temp scripts on exit.  The vpnc-script lives in the Nix
    # store and does not need cleanup.
    trap 'rm -f "$AUTH_SCRIPT" "$PTY_SCRIPT" "$COOKIE_SCRIPT"' EXIT

    # Path to openconnect's HIP report CSD wrapper, baked in at build time so
    # that gpclient can submit the host integrity check required to unblock the
    # VPN data plane.
    GP_CSD_WRAPPER="${openconnect}/libexec/openconnect/hipreport.sh"
    export GP_CSD_WRAPPER

    # Now run the main script
    ${builtins.readFile ../scripts/gp-connect-auto}
  '';
}

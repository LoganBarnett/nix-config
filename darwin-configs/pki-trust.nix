################################################################################
# Trust certificates beyond /etc/ssl on macOS.  SSL_CERT_FILE points Nix-built
# tools at security.pki's bundle, and darwin-tls-trust trusts
# security.pki.keychain.certificateFiles in the System Keychain for Safari and
# other native apps.
#
# This adds no certificates itself.  Other people's hosts import it, so
# personal CAs belong in the host or in darwin.nix, not here.
################################################################################
{ ... }:
{
  imports = [
    ../darwin-modules/darwin-tls-trust.nix
  ];
  # nixpkgs' OpenSSL on macOS defaults to the Nix installer's bundle, which
  # lacks security.pki.certificateFiles.  NIX_SSL_CERT_FILE does not fix that
  # either, because OpenSSL itself only reads SSL_CERT_FILE.  NixOS needs
  # nothing similar: its OpenSSL already defaults to the system bundle.
  environment.variables.SSL_CERT_FILE = "/etc/ssl/certs/ca-certificates.crt";
  security.pki.keychain.trustNixTlsCertificates = true;
}

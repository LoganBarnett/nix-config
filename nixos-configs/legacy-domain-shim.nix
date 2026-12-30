################################################################################
# Keeps the old .proton names answering while devices move to the hodon's
# domain.  A .proton name resolves as a CNAME to the hodon name, and an HTTPS
# service answers a .proton request with a redirect to its hodon name.  Ending
# the shim is removing this file, its import in linux-host.nix, and the
# proton-ca files under secrets.
################################################################################
{ config, lib, ... }:
let
  legacy = "proton";
  inherit (config.hodon) domain;
  dns = config.hodon.services.dns;
  dnsHere = dns.enable && dns.hostName == config.hodix.host.name;
  # The names this host serves under the hodon's domain.
  served = lib.optionals config.services.https.enable (
    lib.filter (lib.hasSuffix ".${domain}") (
      lib.attrNames (
        lib.filterAttrs (_: fqdn: fqdn.enable) config.services.https.fqdns
      )
    )
  );
  legacyName = fqdn: "${lib.removeSuffix ".${domain}" fqdn}.${legacy}";
  certificate = "tls-legacy-${legacy}";
in
{
  config = lib.mkMerge [
    (lib.mkIf dnsHere {
      services.dnsmasq.settings = {
        local = [ "/${legacy}/" ];
        cname =
          lib.mapAttrsToList (
            name: _: "${name}.${legacy},${name}.${domain}"
          ) config.hodon.hosts
          ++ lib.mapAttrsToList (
            alias: host: "${alias}.${legacy},${host}.${domain}"
          ) config.hodix.dns.aliases;
      };
      services.blocky.settings.conditional.mapping.${legacy} = "127.0.0.1:${
        toString (lib.head (lib.toList config.services.dnsmasq.settings.port))
      }";
    })
    (lib.mkIf (served != [ ]) {
      # The root that signed every certificate before the hodon's root.  The
      # wildcard below is the only certificate it still signs.
      age.secrets.proton-ca = {
        intermediary = true;
        rekeyFile = ../secrets/proton-ca.age;
        settings = {
          tls = {
            domain = legacy;
            subject = {
              country = "US";
              state = "Oregon";
              location = "Portland";
              organization = "Barnett family";
              organizational-unit = "IT Department";
            };
            validity = 365 * 5;
          };
        };
        generator.script = "tls-ca-root";
      };
      # One certificate for every .proton name, signed by the root the devices
      # already trust.
      age.secrets."${certificate}.key" = {
        generator = {
          dependencies = [ config.age.secrets.proton-ca ];
          script = "tls-signed-certificate";
        };
        settings = {
          root-certificate = config.age.secrets.proton-ca;
          fqdn = "*.${legacy}";
        };
        group = "tls-leaf";
        mode = "0440";
      };
      services.nginx.virtualHosts = lib.listToAttrs (
        map (
          fqdn:
          lib.nameValuePair (legacyName fqdn) {
            # nginx hands a connection to the servers on its own listen
            # address alone, so this one listens where the service does.
            inherit (config.services.nginx.virtualHosts.${fqdn}) listen;
            addSSL = true;
            sslCertificate = ../secrets/generated/${certificate}.crt;
            sslCertificateKey = config.age.secrets."${certificate}.key".path;
            globalRedirect = fqdn;
          }
        ) served
      );
    })
  ];
}

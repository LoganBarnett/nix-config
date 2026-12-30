################################################################################
# The DNS host's own additions.  hodix runs blocky, dnsmasq, and unbound from
# the facts.  proton adds the HTTPS front for blocky's API, its metrics, lease
# logging, and the checks that watch the chain.
################################################################################
{
  config,
  facts,
  lib,
  ...
}:
let
  inherit (config.hodix.host) fqdn;
  dnsmasqPort = lib.head (lib.toList config.services.dnsmasq.settings.port);
in
{
  networking.dnsAliases = [ "blocky" ];
  networking.monitors = [ "dnsmasq" ];
  services.https.fqdns."blocky.${facts.network.domain}" = {
    enable = true;
    internalPort = config.services.blocky.settings.ports.http;
  };
  services.blocky.settings = {
    ports.http = 4000;
    prometheus.enable = true;
  };
  services.dnsmasq.settings.log-dhcp = true;
  services.goss.checks =
    let
      via-blocky = {
        resolvable = true;
        server = "127.0.0.1";
        timeout = 3000;
      };
    in
    {
      http."https://blocky.${facts.network.domain}/" = {
        status = 200;
        timeout = 5000;
      };
      http."https://blocky.${facts.network.domain}/api/blocking/status" = {
        status = 200;
        timeout = 3000;
      };
      # Blocky binds to :: (IPv6 any), which also accepts IPv4 connections via
      # IPv4-mapped IPv6 addresses.
      port."udp6:53".listening = true;
      port."tcp6:53".listening = true;
      port."udp:${toString dnsmasqPort}".listening = true;
      port."udp:67".listening = true;
      dns = {
        # Resolution through the chain to upstream.
        "example.com" = via-blocky;
        # Resolution of the hodon's own zone through dnsmasq.
        ${fqdn} = via-blocky;
        # A missing reverse zone in blocky's conditional mapping makes blocky
        # answer NXDOMAIN itself, and dnsmasq is never asked.  The PTR prefix
        # makes goss query a PTR record.  The key must be the bare address,
        # since goss derives the in-addr.arpa name from it.
        "PTR:${config.hodix.host.ipv4.address}" = via-blocky;
      };
      service.blocky = {
        enabled = true;
        running = true;
      };
      service.dnsmasq = {
        enabled = true;
        running = true;
      };
    };
}

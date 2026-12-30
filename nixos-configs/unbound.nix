################################################################################
# Unbound is the hodon's recursor, and hodix runs it.  proton sizes its cache
# and opens a control socket for `unbound-control stats_noreset`.
#
# Running our own recursor is what makes DNSBL lookups work.  Spamhaus and
# its kind refuse the shared public resolvers and answer them with
# 127.255.255.254, which a naive consumer reads as "listed".  Acceptance
# check: `dig @silicon.<domain> dbltest.com.dbl.spamhaus.org` returns
# 127.0.1.2.  Anything returning 127.255.255.254 means the query escaped
# through a public resolver.
################################################################################
{ ... }:
{
  services.unbound = {
    localControlSocketPath = "/run/unbound/unbound.ctl";
    settings.server = {
      # 64M each is generous for a household but cheap on silicon.
      msg-cache-size = "64m";
      rrset-cache-size = "64m";
      cache-min-ttl = 300;
      cache-max-ttl = 86400;
      # Serve stale answers while a refresh is in flight for at most an hour.
      serve-expired-ttl = 3600;
    };
  };

  # Unbound binds 127.0.0.1:5354 so the port check is udp/tcp (IPv4), not
  # udp6/tcp6 like blocky.
  services.goss.checks = {
    port."udp:5354" = {
      listening = true;
      ip = [ "127.0.0.1" ];
    };
    port."tcp:5354" = {
      listening = true;
      ip = [ "127.0.0.1" ];
    };
    service.unbound = {
      enabled = true;
      running = true;
    };
  };
}

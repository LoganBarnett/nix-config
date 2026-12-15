################################################################################
# nginx capacity for the binary caches.
#
# Lix fans narinfo lookups out over HTTP/2.  One switch can open a few thousand
# streams across attic and ncps.  Each proxied stream holds a worker connection.
# The compiled default of 512 per worker returned 500s mid-deploy.
#
# Both directives are process-wide and cannot live in a server block.  attic.nix
# and ncps.nix each import this file.  The module system imports a path once.
# Nothing is duplicated.  Both numbers are generous guesses, not measurements.
################################################################################
{ ... }:
{
  services.nginx = {
    eventsConfig = "worker_connections 4096;";
    # Each proxied connection uses two descriptors.  The systemd soft limit is
    # 1024.  Nginx raises its own limit here.
    appendConfig = "worker_rlimit_nofile 16384;";
  };
}

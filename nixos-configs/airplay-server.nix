################################################################################
# Configure this NixOS host to act as an Airplay server.
#
# There might be difficulty with this on a host that acts a desktop and thus I
# don't necessarily want the main audio hijacked.  This might better be deferred
# to a Pi.
#
# Untested since upgrading to NixOS 25.11.
################################################################################
{ lib, host-id, ... }:
{
  users.users.logan.extraGroups = [ "pipewire" ];
  users.users.shairport.extraGroups = [ "pipewire" ];
  systemd.services.shairport-sync.environment.PULSE_RUNTIME_PATH = "/run/pulse";
  services.pipewire = {
    enable = true;
    systemWide = true;
    pulse.enable = true;
  };
  services.shairport-sync = {
    enable = true;
    settings = {
      general = {
        name = "${host-id}-speakers";
        output_backend = "pulseaudio";
      };
      diagnostics.log_verbosity = 3;
    };
    openFirewall = true;
  };
  # Avahi = mDNS/Bonjour. Needed for discovery.
  services.avahi = {
    enable = true;
    # domainName = "${host-id}.${facts.network.domain}";
    # Enable .local name resolution (IPv4)
    nssmdns4 = true;
    # Enable .local name resolution (IPv6).
    nssmdns6 = true;
    settings.publish = {
      # Publish this host.
      disable-publishing = false;
      # Include addresses.
      publish-addresses = true;
      publish-workstation = true;
    };
    # If your sender is on a different VLAN, Avahi can reflect mDNS:
    # reflector = true;  # only if you truly need cross-subnet discovery
    openFirewall = true;
  };
}

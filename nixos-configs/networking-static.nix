################################################################################
# Switch to systemd-network or whatever it is NixOS wants to use.
#
# This is in part because WiFi via `networking.wireless` is mutually exclusive
# to NetworkManager.  NetworkManager is better for most server hosts, but
# probably not great for laptops which need to roam freely.
################################################################################
{ ... }: {
  # Hah!  If you disable networkmanager, you'll basically lose your network
  # stack.  Turn DHCP on to allow routes, IPs, etc to get stood up
  # automatically.
  networking.useDHCP = true;
  networking.networkmanager.enable = false;
  # useDHCP puts a DHCP client on every Ethernet port, cabled or not, and
  # networkd-wait-online waits for each until it gives up.  One routable
  # interface is online.
  systemd.network.wait-online.anyInterface = true;
  # WireGuard keeps its scripted units under networkd.  The NAT hooks and the
  # per-peer units in wireguard/server-standard.nix exist only on that backend.
  networking.wireguard.useNetworkd = false;
}

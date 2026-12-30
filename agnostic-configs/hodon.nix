################################################################################
# The proton hodon, as hodix reads it.  Everything here derives from
# nixos-modules/facts.nix, which stays the source of truth for proton's own
# modules.  The flake hands this file to hodix.lib.mkHodon, and hodix imports it
# on every host.
################################################################################
{ lib, ... }:
let
  facts = import ../nixos-modules/facts.nix;
  inherit (facts.network)
    hodon-name
    hosts
    users
    vlans
    ;
  secrets = ../secrets;
  # A host this flake builds.  Phones and appliances state no system, and iOS
  # is not one Nix builds.
  built =
    host:
    host ? system
    && (
      lib.hasSuffix "-linux" host.system || lib.hasSuffix "-darwin" host.system
    );
  macAddresses =
    host:
    lib.unique (
      map lib.toLower (
        (host.macAddresses or [ ]) ++ lib.optional (host ? mac) host.mac
      )
    );
  # Every fixed address today is on the legacy network.
  legacyAddress = host: "${vlans.legacy.prefix}.${toString host.ipv4}";
  hodonHost =
    _: host:
    {
      managed = built host;
      system = if built host then host.system else null;
      interfaces = lib.optionalAttrs (host ? ipv4 || macAddresses host != [ ]) {
        legacy = {
          macAddresses = macAddresses host;
        }
        // lib.optionalAttrs (host ? ipv4) {
          ipv4.address = legacyAddress host;
        };
      };
    }
    // lib.optionalAttrs (host ? blockProfiles) {
      inherit (host) blockProfiles;
    };
  persons = lib.filterAttrs (_: user: user.type == "person") users;
  # A committed public host key with no private half beside it.  agenix
  # generate would mint a new pair and overwrite the public half, and the host
  # would decrypt nothing after that.
  orphanedPublicKeys = lib.filter (
    name:
    builtins.pathExists (secrets + "/generated/${name}-ssh-host-key.pub")
    && !builtins.pathExists (secrets + "/generated/${name}-ssh-host-key.age")
  ) (lib.attrNames (lib.filterAttrs (_: built) hosts));
  # The host a service runs on is in that host's imports.  The facts cannot
  # read a host's configuration, so the account's home is restated here.
  on =
    host: accounts:
    lib.mapAttrs (_: description: {
      inherit description;
      consumers = [ host ];
    }) accounts;
in
{
  hodon = {
    name = hodon-name;
    defaultHostName = "silicon";
    hostnames.convention = "periodic-table";
    networks = lib.mapAttrs (name: vlan: {
      vlanId = vlan.id;
      ipv4 = {
        cidr = "${vlan.prefix}.0/${toString vlan.prefixLength}";
      }
      // lib.optionalAttrs (name == "legacy") {
        # The consumer router.  The lease range is the one it never handed
        # out, so a device keeps its address as the server changes.
        gateway = "${vlan.prefix}.254";
        leases = {
          from = "${vlan.prefix}.175";
          to = "${vlan.prefix}.250";
        };
      };
    }) vlans;
    hosts = lib.mapAttrs hodonHost hosts;
    users = lib.mapAttrs (_: user: { fullName = user.full-name; }) persons;
    groups = lib.mkMerge (
      lib.mapAttrsToList (
        name: user:
        lib.genAttrs (user.ldap-groups or [ ]) (_: {
          members = [ name ];
        })
      ) persons
    );
    serviceAccounts =
      on "silicon" {
        silicon-alertmanager-service =
          "AlertManager service account on silicon, for posting alerts.";
        silicon-authelia-service = "Authelia LDAP bind account on silicon.";
        silicon-authelia-logustus-service =
          "Authelia logustus LDAP bind account on silicon.";
        silicon-freeradius-service = "FreeRADIUS LDAP bind account on silicon.";
        silicon-gitea-service = "Gitea service account on silicon.";
        silicon-grafana-service = "Grafana service account on silicon.";
        silicon-matrix-service = "Matrix service account on silicon.";
        silicon-nextcloud-service = "Nextcloud service account on silicon.";
        mastodon-proton = "Mastodon proton SMTP service account.";
        mastodon-logustus = "Mastodon logustus SMTP service account.";
        mastodon-meshward = "Mastodon meshward SMTP service account.";
        stalwart = "Stalwart mail service account.";
      }
      // on "selenium" {
        selenium-octoprint-service = "OctoPrint service account on selenium.";
      };
    services.dns.blocking = {
      # Setting any group replaces hodix's whole set, so the shared groups are
      # restated.  gaming and video-streaming are served by dns-smart-block on
      # the DNS host, one list per classifier.
      lists = {
        ads = [
          "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts"
          "https://big.oisd.nl/domainswild"
          "https://blocklistproject.github.io/Lists/ads.txt"
          "https://blocklistproject.github.io/Lists/tracking.txt"
        ];
        adult = [ "https://blocklistproject.github.io/Lists/porn.txt" ];
        malware = [
          "https://blocklistproject.github.io/Lists/abuse.txt"
          "https://blocklistproject.github.io/Lists/crypto.txt"
          "https://blocklistproject.github.io/Lists/fraud.txt"
          "https://blocklistproject.github.io/Lists/phishing.txt"
          "https://blocklistproject.github.io/Lists/piracy.txt"
          "https://blocklistproject.github.io/Lists/ransomware.txt"
          "https://blocklistproject.github.io/Lists/scam.txt"
        ];
        gaming = [ "http://localhost:3000/blocklist?type=gaming" ];
        video-streaming = [
          "http://localhost:3000/blocklist?type=video-streaming"
        ];
      };
      profiles = {
        adult = [
          "ads"
          "malware"
        ];
        child = [
          "ads"
          "adult"
          "gaming"
          "malware"
          "video-streaming"
        ];
        kid-gaming-rig = [
          "ads"
          "adult"
          "malware"
          "video-streaming"
        ];
        streaming-device = [
          "ads"
          "adult"
          "gaming"
        ];
        # The DNS host classifies domains, so it must resolve every one.
        unrestricted = [ ];
        default = [
          "ads"
          "adult"
          "gaming"
          "malware"
          "video-streaming"
        ];
      };
    };
  };
  hodix.tls.root.subject = {
    country = "US";
    state = "Oregon";
    location = "Portland";
    organization = "Barnett family";
    organizational-unit = "IT Department";
  };
  hodix.facts.failures = map (
    name:
    "secrets/generated/${name}-ssh-host-key.pub has no private half beside "
    + "it, so agenix generate would replace the key ${name} already runs.  "
    + "Run derivations/host-key-capture/host-key-capture ${name} first."
  ) orphanedPublicKeys;
}

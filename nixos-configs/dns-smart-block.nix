################################################################################
# DNS Smart Block - LLM-powered DNS classification and blocking.
#
# Provides gaming and video streaming classifiers that watch Blocky DNS logs,
# classify domains using Ollama LLM, and serve dynamic blocklists via HTTP API.
################################################################################
{ config, facts, ... }:
{
  networking.dnsAliases = [ "dns-smart-block" ];
  networking.monitors = [ "dns-smart-block" ];
  # Admin interface secrets for HTTP Basic Auth.
  age.secrets = {
    dns-smart-block-admin-password = {
      generator.script = "long-passphrase";
    };
    dns-smart-block-admin-htpasswd = {
      generator = {
        script = "htpasswd";
        dependencies = [
          config.age.secrets.dns-smart-block-admin-password
        ];
      };
      settings = {
        username = "admin";
      };
      mode = "0440";
      owner = "nginx";
      group = "nginx";
    };
  };

  # DNS Smart Block - LLM-powered DNS blocking with gaming and video streaming
  # classification.
  services.dns-smart-block = {
    enable = true;

    # Exclude the hodon's own names from LLM classification.  These are
    # private infrastructure names that are never gaming or streaming sites, and
    # excluding them prevents the classifier from wasting LLM calls on them
    # while still recording every resolution in the event log.
    excludeSuffixes = [ ".${facts.network.domain}" ];

    # Ollama LLM server configuration.
    ollama = {
      url = "https://ollama.${facts.network.domain}";
      model = "llama3.1:8b";
    };

    # Enable gaming and video streaming classifiers.
    classifiers = {
      gaming = {
        enable = true;
        preset = "gaming";
        minConfidence = 0.8;
        ttlDays = 90;
      };
      video-streaming = {
        enable = true;
        preset = "video-streaming";
        minConfidence = 0.8;
        ttlDays = 90;
      };
    };

    # Watch blocky's log for domains to classify.  The blocky integration
    # below is off, so its defaults for reading that log are restated here.
    logProcessor = {
      enable = true;
      logSource = "cmd:journalctl --follow --unit=blocky.service";
      domainPattern =
        ''question_name=(\w(?:[\w-]*\w)?(?:\.\w(?:[\w-]*\w)?)+)\.'';
      lineFilter = "response_type=RESOLVED";
      ipPattern = ''answer=(?:A|AAAA) \(([0-9a-fA-F:.]+)\)'';
    };

    # Serve blocklists via HTTP API. Bind to all interfaces to allow
    # Prometheus scraping from other hosts.
    blocklistServer = {
      enable = true;
      # The module serves on a Unix socket unless its blocky integration is on.
      # Blocky and Prometheus both fetch over TCP, so the socket needs to be
      # disabled.
      publicSocket = null;
      publicBindHost = "0.0.0.0";
      publicBindPort = 3000;
      # Changed from default 8080 to 8083 to avoid conflict with goss-exporter.
      adminBindPort = 8083;
    };

    # Use built-in PostgreSQL and NATS.
    database.enable = true;
    nats.enable = true;

    # Declarative classification overrides.  These are reconciled into the
    # database on each service start and never expire.
    provisionedClassifications = [
      {
        domain = "conjuguemos.com";
        classificationType = "all";
        isMatchingSite = false;
        reasoning =
          "This is a Spanish edutainment site endorsed by the school district.";
      }
      {
        domain = "codeload.github.com";
        classificationType = "all";
        isMatchingSite = false;
        reasoning =
          "GitHub code download CDN -- never a gaming or streaming site.";
      }
      {
        domain = "dndbeyond.com";
        classificationType = "all";
        isMatchingSite = false;
        reasoning = "Allow guests to still play D&D.";
      }
      {
        domain = "www.dndbeyond.com";
        classificationType = "all";
        isMatchingSite = false;
        reasoning = "Allow guests to still play D&D.";
      }
      {
        domain = "media.dndbeyond.com";
        classificationType = "all";
        isMatchingSite = false;
        reasoning = "Allow guests to still play D&D.";
      }
      {
        domain = "game-log-rest-live.dndbeyond.com";
        classificationType = "all";
        isMatchingSite = false;
        reasoning = "Allow guests to still play D&D.";
      }
      {
        domain = "github.com";
        classificationType = "gaming";
        isMatchingSite = false;
        reasoning =
          "GitHub is a software development platform, not a gaming site.";
      }
      {
        domain = "registry.ollama.ai";
        classificationType = "all";
        isMatchingSite = false;
        reasoning =
          "Ollama model registry -- AI infrastructure, not a gaming or streaming site.";
      }
    ];

    # The integration writes blocky's deprecated blackLists key, and blocky's
    # migration of that key discards denylists.  The classifier lists are named
    # in hodon.services.dns.blocking.lists instead.
    integrations.blocky.enable = false;
  };

  # Register a tank volume so the DNS Smart Block database is exported before
  # each Restic backup.  There is no application data directory to back up
  # (the service manages its own storage internally), so backupData is false.
  tankVolumes.volumes.dns-smart-block = {
    pgDatabase = config.services.dns-smart-block.database.name;
    backupData = false;
  };

  # TLS termination for admin interface.
  services.https.fqdns."dns-smart-block.${facts.network.domain}" = {
    enable = true;
    internalPort =
      config.services.dns-smart-block.blocklistServer.adminBindPort;
  };

  # Nginx proxy configuration for admin interface with HTTP Basic Auth.
  services.nginx.virtualHosts."dns-smart-block.${facts.network.domain}" = {
    locations."/" = {
      basicAuth = "DNS Smart Block Admin";
      basicAuthFile = config.age.secrets.dns-smart-block-admin-htpasswd.path;
    };
  };
}

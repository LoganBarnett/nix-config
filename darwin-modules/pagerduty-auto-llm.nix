################################################################################
# Runs an LLM agent against fresh PagerDuty incidents assigned to a user, and
# keeps each incident snoozed while the agent works on it.
#
# Each listener becomes two sytter sytts.  The dispatch sytt polls PagerDuty
# every minute.  It takes the oldest triggered incident assigned to the user
# that passes the source and window filters.  It snoozes that incident and runs
# the program with a prompt built from the template.  The keepalive sytt
# re-snoozes while the agent runs, up to a wall-clock budget per incident.  The
# agent decides for itself whether to acknowledge the incident.  Anything else
# lets the snooze lapse, and PagerDuty pages as it would have.
#
# The token is the agenix secret `pagerduty-<name>-user-token`, read at run
# time.  `rekeyFile` has no default on purpose.  A default inside this flake
# would make a private wrapper's secret owned by nix-config in agenix-rekey's
# eyes.  The options that identify a workplace have no defaults for the same
# reason.
################################################################################
{
  config,
  flake-inputs,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    concatMapAttrs
    concatStringsSep
    filterAttrs
    literalExpression
    mapAttrs'
    mapAttrsToList
    mkDefault
    mkIf
    mkOption
    nameValuePair
    types
    ;
  cfg = config.services.pagerduty-auto-llm;
  enabled = filterAttrs (_: listener: listener.enable) cfg.listeners;
  tool = pkgs.callPackage ../derivations/pagerduty-auto-llm/default.nix { };
  json = pkgs.formats.json { };
  # sytter creates this directory and hands it to the primary user.
  dataDir = config.services.sytter.data-path;
  secretName = name: "pagerduty-${name}-user-token";
  stateDir = name: "${dataDir}/pagerduty-auto-llm/${name}";
  logFile = name: "${dataDir}/pagerduty-auto-llm-${name}.log";
  configFile =
    name: listener:
    json.generate "pagerduty-auto-llm-${name}.json" {
      token_file = config.age.secrets.${secretName name}.path;
      from_email = listener.fromEmail;
      user_id = listener.userId;
      inherit (listener) sources;
      window =
        if listener.window == null then
          null
        else
          {
            inherit (listener.window) start end;
            time_zone = listener.window.timeZone;
          };
      max_incident_age_seconds = listener.maxIncidentAge;
      snooze_chunk_seconds = listener.snooze.chunk;
      snooze_lead_seconds = listener.snooze.lead;
      snooze_budget_seconds = listener.snooze.budget;
      run_timeout_seconds = listener.runTimeout;
      kill_after_seconds = listener.killAfter;
      max_attempts = listener.maxAttempts;
      prune_days = listener.pruneDays;
      prompt_max_bytes = listener.promptMaxBytes;
      token_environment_variable = listener.tokenEnvironmentVariable;
      state_dir = stateDir name;
      log_file = logFile name;
      working_directory = listener.workingDirectory;
      template_file = listener.templateFile;
      inherit (listener) marker program args;
      prompt_flag = listener.promptFlag;
      prompt_via_stdin = listener.promptViaStdin;
    };
  invoke =
    name: listener: subcommand:
    "${tool}/bin/pagerduty-auto-llm ${subcommand} --config ${
      configFile name listener
    }";
  shell = script: {
    kind = "shell";
    inherit script;
  };
  everyMinute = [
    {
      kind = "cron";
      cron = "0 * * * * *";
    }
  ];
  sytts = name: listener: {
    "pagerduty-${name}-run" = {
      name = "PagerDuty auto-llm ${name}: dispatch";
      description = ''
        Snooze the oldest fresh incident that passes the ${name} filters and
        run the agent on it.
      '';
      # Exactly one trigger.  sytter gives each trigger its own executor loop,
      # so a second trigger would dispatch concurrently with this one.
      triggers = everyMinute;
      conditions = [ (shell (invoke name listener "condition")) ];
      executors = [ (shell (invoke name listener "run")) ];
    };
    "pagerduty-${name}-keepalive" = {
      name = "PagerDuty auto-llm ${name}: keepalive";
      description = ''
        Re-snooze ${name} incidents whose agent is still running, until the
        per-incident deadline.
      '';
      triggers = everyMinute;
      conditions = [ (shell (invoke name listener "keepalive --check")) ];
      executors = [ (shell (invoke name listener "keepalive")) ];
    };
  };
  windowType = types.submodule {
    options = {
      start = mkOption {
        type = types.strMatching "^[0-2][0-9]:[0-5][0-9]$";
        example = "22:00";
        description = "Local time from which incidents are dispatched.";
      };
      end = mkOption {
        type = types.strMatching "^[0-2][0-9]:[0-5][0-9]$";
        example = "07:00";
        description = ''
          Local time at which dispatching stops.  An end before the start
          wraps midnight.  A run already underway continues past it.
        '';
      };
      timeZone = mkOption {
        type = types.str;
        default =
          if config.time.timeZone != null then
            config.time.timeZone
          else
            throw
              "pagerduty-auto-llm: window.timeZone needs a value because time.timeZone is unset on this host.";
        defaultText = literalExpression "config.time.timeZone";
        example = "America/Los_Angeles";
        description = ''
          IANA zone name the window is read in.  Defaults to the host's
          `time.timeZone`.  Required when that is unset.
        '';
      };
    };
  };
  listenerType = types.submodule {
    options = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = ''
          Whether to run this listener.  Disable one whose token has not been
          issued yet.  Its `rekeyFile` is then never read.
        '';
      };
      user = mkOption {
        type = types.str;
        default = config.system.primaryUser;
        defaultText = literalExpression "config.system.primaryUser";
        description = ''
          Login user who owns the token secret.  sytter runs as the console
          user.  That user must be this one, or the agent cannot find its
          credentials.
        '';
      };
      rekeyFile = mkOption {
        type = types.path;
        description = ''
          The PagerDuty user API token, encrypted for agenix-rekey.  A user
          token, not an integration key, so "assigned to me" resolves and
          the snooze carries the user's name.  By convention
          `secrets/issued/pagerduty-<host-id>-user-token.age` in the flake
          that owns the listener.
        '';
      };
      fromEmail = mkOption {
        type = types.str;
        example = "me@example.com";
        description = ''
          The user's PagerDuty login email.  PagerDuty requires it in a
          `From` header on every write.
        '';
      };
      userId = mkOption {
        type = types.str;
        example = "PABC123";
        description = "The PagerDuty user id whose assigned incidents count.";
      };
      sources = mkOption {
        type = types.listOf types.str;
        default = [ "email" ];
        description = ''
          Channel types of an incident's first trigger log entry that
          qualify, such as `email` or `api`.  An empty list disables the
          filter.
        '';
      };
      window = mkOption {
        type = types.nullOr windowType;
        default = null;
        description = ''
          Local time window inside which incidents are dispatched.  Null
          dispatches at any hour.
        '';
      };
      maxIncidentAge = mkOption {
        type = types.ints.positive;
        # Ten minutes was a coin flip.
        default = 600;
        description = ''
          Seconds since an incident was created within which it may be
          dispatched.  An older incident has had time to page someone and is
          not this listener's to silence.
        '';
      };
      snooze = {
        chunk = mkOption {
          type = types.ints.positive;
          # Ten minutes was a coin flip.
          default = 600;
          description = "Seconds per snooze.";
        };
        lead = mkOption {
          type = types.ints.positive;
          # Two and a half ticks, so one missed tick cannot let a chunk lapse.
          default = 150;
          description = ''
            Seconds before a snooze ends at which the keepalive renews it.
            At least two minutes.
          '';
        };
        budget = mkOption {
          type = types.ints.positive;
          # Run timeout, kill-after, lead, two ticks, and a margin.
          default = 2200;
          description = ''
            Seconds after the first snooze past which nothing is snoozed
            again, whatever the agent is doing.  Must exceed `runTimeout`
            plus `killAfter` plus `snooze.lead` plus two minutes.
          '';
        };
      };
      runTimeout = mkOption {
        type = types.ints.positive;
        # Thirty minutes was a coin flip.
        default = 1800;
        description = "Seconds an attempt may run before it is killed.";
      };
      killAfter = mkOption {
        type = types.ints.positive;
        default = 30;
        description = ''
          Seconds after the timeout's TERM before the agent gets KILL.
        '';
      };
      maxAttempts = mkOption {
        type = types.ints.positive;
        default = 2;
        description = ''
          Attempts per dispatch.  A non-zero exit is retried inside the same
          snooze.  An incident is never dispatched a second time.
        '';
      };
      pruneDays = mkOption {
        type = types.ints.positive;
        # Two weeks was a coin flip.
        default = 14;
        description =
          "Days after dispatch at which an incident's state is deleted.";
      };
      promptMaxBytes = mkOption {
        type = types.ints.positive;
        default = 200000;
        description = ''
          Largest substituted prompt the agent is handed.  Email bodies ride
          along in the payload, and macOS caps an argument list at one
          megabyte.
        '';
      };
      tokenEnvironmentVariable = mkOption {
        type = types.nullOr types.str;
        default = "PAGERDUTY_TOKEN";
        description = ''
          Environment variable that carries the token into the agent's
          process, so its own PagerDuty tools need no credential store.  Null
          exports nothing.
        '';
      };
      workingDirectory = mkOption {
        type = types.str;
        example = "/Users/me/dev/agent-harness";
        description = ''
          Directory the program runs in.
        '';
      };
      templateFile = mkOption {
        type = types.str;
        example = "/Users/me/dev/agent-harness/pagerduty-prompt.md";
        description = ''
          Absolute path of the prompt template, read at dispatch time so
          edits need no deploy.  `marker` inside it is replaced with the
          incident payload.
        '';
      };
      marker = mkOption {
        type = types.str;
        default = "@PAGERDUTY_PAYLOAD@";
        description = ''
          Text in the template that the payload JSON replaces.  The payload
          holds the incident with its first trigger log entry, and its
          alerts.
        '';
      };
      program = mkOption {
        type = types.str;
        example = literalExpression ''"''${config.nix.package}/bin/nix"'';
        description = "Absolute path of the program that runs the agent.";
      };
      args = mkOption {
        type = types.listOf types.str;
        default = [ ];
        example = [
          "develop"
          "--command"
          "claude"
          "--print"
          "--output-format"
          "json"
          "--allowedTools"
          "Read,Grep"
          "--"
        ];
        description = ''
          Arguments placed before the prompt.  End with `--` when the last
          option is variadic, or it swallows the prompt.  `--allowedTools` is
          one.
        '';
      };
      promptFlag = mkOption {
        type = types.str;
        default = "";
        example = "--prompt";
        description = ''
          Flag placed before the prompt argument.  Empty makes the prompt the
          final positional argument.
        '';
      };
      promptViaStdin = mkOption {
        type = types.bool;
        default = false;
        description = ''
          Feed the prompt on stdin instead of as an argument.  `promptFlag`
          is then unused.
        '';
      };
    };
  };
in
{
  imports = [ flake-inputs.sytter.darwinModules.default ];

  options.services.pagerduty-auto-llm.listeners = mkOption {
    default = { };
    description = ''
      Listeners keyed by name.  Each enabled listener yields the agenix
      secret `pagerduty-<name>-user-token` and the sytts
      `pagerduty-<name>-run` and `pagerduty-<name>-keepalive`.
    '';
    type = types.attrsOf listenerType;
  };

  config = mkIf (enabled != { }) {
    assertions = mapAttrsToList (name: listener: {
      assertion =
        listener.snooze.lead >= 120
        && listener.snooze.chunk > listener.snooze.lead + 60
        &&
          listener.runTimeout + listener.killAfter + listener.snooze.lead + 120
          < listener.snooze.budget
        && (
          listener.window == null
          || listener.window.start != listener.window.end
        );
      message = ''
        services.pagerduty-auto-llm.listeners.${name}: snooze.lead must be
        at least 120, snooze.chunk must exceed snooze.lead by more than 60,
        snooze.budget must exceed runTimeout + killAfter + snooze.lead +
        120, and a window's start and end must differ.
      '';
    }) enabled;

    # sytter's overlay builds it against this host's nixpkgs.  The flake
    # package builds against the nixpkgs sytter pins and is tested with.
    nixpkgs.overlays = [
      (final: prev: {
        sytter =
          flake-inputs.sytter.packages.${final.stdenv.hostPlatform.system}.default;
      })
    ];

    services.sytter = {
      enable = true;
      # 8080 is taken on at least one host.  8422 is what scandium settled
      # on.
      http-port = mkDefault 8422;
      sytters = concatMapAttrs sytts enabled;
    };

    age.secrets = mapAttrs' (
      name: listener:
      nameValuePair (secretName name) {
        inherit (listener) rekeyFile;
        # The sytts run as the login user, not as root.
        mode = "0400";
        owner = listener.user;
      }
    ) enabled;

    # Short-lived runs append to the log and nothing holds it open, so newsyslog
    # rotates it.  N skips the signal on rotation.  J bzip2s the archives.  Size
    # is in KB and count is archives retained.
    environment.etc."newsyslog.d/pagerduty-auto-llm.conf".text = ''
      # logfilename [owner:group] mode count size when flags
      ${concatStringsSep "\n" (
        mapAttrsToList (
          name: listener:
          "${logFile name} ${listener.user}:staff 640 5 10240 * NJ"
        ) enabled
      )}
    '';
  };
}

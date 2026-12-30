################################################################################
# Declares auth.ldap.users and auth.ldap.groups so a service can name the LDAP
# identities it uses inline.  The accounts themselves are hodon.serviceAccounts.
# Naming one here says this host reads its password, and which group may.
#
# The LDAP server gathers auth.ldap.groups from every host through
# specialArgs.nodes.
################################################################################
{
  config,
  lib,
  ...
}:
let
  inherit (lib) mkOption types;
  inherit (types)
    attrsOf
    listOf
    str
    submodule
    ;
  enabled = lib.filterAttrs (_: user: user.enable) config.auth.ldap.users;
  host = config.hodix.host.name;
  accounts = config.hodon.serviceAccounts;
in
{
  options.auth.ldap = {
    users = mkOption {
      type = attrsOf (submodule {
        options = {
          enable = lib.mkEnableOption "LDAP user" // {
            default = true;
          };
          group = mkOption {
            type = str;
            default = "root";
            description = "Unix group that reads the account's password file.";
          };
        };
      });
      default = { };
      description = ''
        Service accounts this host binds to LDAP as.  Each must be a
        `hodon.serviceAccounts` entry naming this host as a consumer.
      '';
    };

    groups = mkOption {
      type = attrsOf (submodule {
        options = {
          description = mkOption {
            type = str;
            default = "";
            description = "Optional group description.";
          };
          members = mkOption {
            type = listOf str;
            default = [ ];
            description = "LDAP usernames that are members of this group.";
          };
        };
      });
      default = { };
      description = "LDAP groups contributed by this host.";
    };
  };

  config = {
    assertions = lib.mapAttrsToList (name: _: {
      assertion =
        accounts ? ${name} && lib.elem host accounts.${name}.consumers;
      message = "auth.ldap.users.${name} on ${
        host
      } is not a hodon.serviceAccounts entry with ${host} among its consumers.";
    }) enabled;
    # hodix declares the password for root alone.
    age.secrets = lib.mapAttrs' (
      name: user:
      lib.nameValuePair "${name}-ldap-password" {
        inherit (user) group;
        mode = "0440";
      }
    ) enabled;
  };
}

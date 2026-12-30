################################################################################
# The LDAP server's additions.  hodix runs the server and feeds it the persons,
# groups, and service accounts in the hodon's facts.  What remains here is what
# the facts cannot say: the groups and members each service declares through
# auth.ldap.groups on its own host, and which group on this host reads a
# service's password.
#
# The groups block is a workaround.  hodix has no group description and takes
# no service account as a member.  When both land, the descriptions and the
# alertmanager membership move into hodon.groups and the block goes, along
# with auth.ldap.groups in nixos-modules/ldap-auth.nix:
#   https://github.com/LoganBarnett/hodix/issues/9
#   https://github.com/LoganBarnett/hodix/issues/10
################################################################################
{
  config,
  lib,
  nodes,
  ...
}:
let
  base-dn = config.hodix.ldap.server.baseDn;
  # Groups from every host, with their members merged.  Darwin and container
  # hosts that do not import ldap-auth.nix contribute an empty attrset.
  all-ldap-groups = lib.foldlAttrs (
    acc: _: hostCfg:
    lib.recursiveUpdate acc (
      lib.attrByPath [ "config" "auth" "ldap" "groups" ] { } hostCfg
    )
  ) { } nodes;
  # An empty description means none.
  description = text: if text != "" then text else null;
in
{
  hodix.ldap.server = {
    # A service's group exists on the service's own host alone, so only the
    # services this host runs name one.
    accounts = lib.mapAttrs (_: user: { inherit (user) group; }) (
      lib.filterAttrs (_: user: user.enable) config.auth.ldap.users
    );
    groups = lib.mapAttrs (_: group: {
      description = description group.description;
      inherit (group) members;
    }) all-ldap-groups;
  };

  # The live units carry these, and the provider removes an attribute it does
  # not see declared.
  services.nix-hapi-ldap.servers.ldap.entries.${base-dn}.entries = {
    "ou=users".description = "Users in the proton network.";
    "ou=groups".description = "Groups in the proton network.";
  };

}

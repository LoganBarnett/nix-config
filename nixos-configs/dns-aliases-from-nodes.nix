################################################################################
# Every host names its own aliases in networking.dnsAliases.  The DNS host
# gathers them here into hodix.dns.aliases, which hodix serves as CNAMEs.
################################################################################
{
  config,
  host-id,
  lib,
  nodes,
  ...
}:
{
  # hodix takes lower-case alias labels only.  DNS is case-insensitive, so a
  # host may spell its alias as it likes.
  hodix.dns.aliases = lib.listToAttrs (
    # This host reads its own aliases from its own configuration.  Reading
    # them through nodes is infinite recursion.
    map (
      alias: lib.nameValuePair (lib.toLower alias) host-id
    ) config.networking.dnsAliases
    ++ lib.concatLists (
      lib.mapAttrsToList (
        name: node:
        map (alias: lib.nameValuePair (lib.toLower alias) name) (
          node.config.networking.dnsAliases or [ ]
        )
      ) (lib.filterAttrs (name: _: name != host-id) nodes)
    )
  );
}

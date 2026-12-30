{
  nix,
  openssh,
  symlinkJoin,
  writeShellApplication,
}:
symlinkJoin {
  name = "postgres-nixpkgs-upgrade";
  paths = [
    (writeShellApplication {
      name = "postgres-nixpkgs-upgrade";
      runtimeInputs = [
        nix
        openssh
      ];
      text = builtins.readFile ./postgres-nixpkgs-upgrade;
    })
    # The operations are sent to the database host over ssh and run with what
    # the host has.  Runtime inputs would prepend store paths the host may not
    # hold.
    (writeShellApplication {
      name = "postgres-nixpkgs-upgrade-reindex";
      text = builtins.readFile ./postgres-nixpkgs-upgrade-reindex;
    })
  ];
}

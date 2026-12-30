{
  agenix-rekey,
  coreutils,
  git,
  jq,
  nix,
  writeShellApplication,
}:
writeShellApplication {
  name = "nix-host-new";
  runtimeInputs = [
    agenix-rekey
    coreutils
    git
    jq
    nix
  ];
  text = builtins.readFile ../scripts/nix-host-new;
}

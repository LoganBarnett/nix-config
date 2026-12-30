{
  coreutils,
  git,
  jq,
  nix,
  openssh,
  rage,
  writeShellApplication,
}:
writeShellApplication {
  name = "host-key-capture";
  runtimeInputs = [
    coreutils
    git
    jq
    nix
    openssh
    rage
  ];
  text = builtins.readFile ./host-key-capture;
}

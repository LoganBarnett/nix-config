# Wrap btop so it picks a color depth the terminal can render.  The wrapper
# keeps the btop name so sudo finds it on PATH, where a shell alias would not
# survive.  The real package is installed beside it for its man page and
# themes.
{
  btop,
  writeShellApplication,
}:
writeShellApplication {
  name = "btop";
  runtimeInputs = [ btop ];
  text = builtins.readFile ./btop;
}

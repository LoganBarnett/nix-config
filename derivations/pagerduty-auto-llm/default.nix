{
  cacert,
  coreutils,
  curl,
  jq,
  writeShellApplicationWithLibs,
}:
writeShellApplicationWithLibs {
  name = "pagerduty-auto-llm";
  libs.BASH_LOGGING = ../../bash-logging;
  runtimeInputs = [
    coreutils
    curl
    jq
  ];
  # nixpkgs' Darwin curl ships no CA bundle and launchd sets no SSL_CERT_FILE,
  # so the script is told where one lives.
  runtimeEnv.CURL_CA_BUNDLE = "${cacert}/etc/ssl/certs/ca-bundle.crt";
  text = builtins.readFile ./pagerduty-auto-llm;
}

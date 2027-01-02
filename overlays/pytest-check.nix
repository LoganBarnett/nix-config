################################################################################
# Skip pytest-check's test_long_locals_follow_verbosity on aarch64-linux.
#
# The test asserts that "99" is absent from pytest's output.  That output
# names the interpreter's store path, and the aarch64-linux python3 path in
# nixpkgs 26.11 contains "99".  nixpkgs master skips the test everywhere in
# NixOS/nixpkgs#603382.  release-26.11 skips it on Darwin alone.  flask-limiter
# runs pytest-check in its checks and OctoPrint needs flask-limiter, so the
# failure blocks selenium.  Drop this overlay once nixpkgs 26.11 carries the
# skip.
################################################################################
final: prev:
let
  onAarch64Linux = final.stdenv.hostPlatform.system == "aarch64-linux";
in
{
  pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
    (pyFinal: pyPrev: {
      pytest-check = pyPrev.pytest-check.overridePythonAttrs (old: {
        disabledTests =
          (old.disabledTests or [ ])
          ++ final.lib.optionals onAarch64Linux [
            "test_long_locals_follow_verbosity"
          ];
      });
    })
  ];
}

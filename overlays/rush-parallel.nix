################################################################################
# Skip the rush tests that cannot pass on darwin under nixpkgs.
#
# nixpkgs builds coreutils as one multi-call binary.  Its `sleep` is a symlink
# to `coreutils`.  macOS names a process after the executable it resolved.  The
# tests that wait for a child named `sleep` therefore time out.  Linux names a
# process after the symlink.  The same tests pass there.  The timeout case of
# the spill test reports no cause on darwin.  Only the test suite is affected.
# Drop this overlay once nixpkgs skips these tests on darwin.
################################################################################
final: prev: {
  rush-parallel = prev.rush-parallel.overrideAttrs (old: {
    checkFlags =
      let
        skippedTests = [
          # go test takes a single -skip, so the nixpkgs entry is repeated.
          "TestLinuxLongExecutableExclusions"
          "TestStopFailureHonorsExecutedProgramExclusion"
          "TestUnregisteredCleanupHonorsChildExclusion"
          "TestSpillFinishFailureSurvivesTerminalErrors"
        ];
      in
      if final.stdenv.hostPlatform.isDarwin then
        [ "-skip=^${final.lib.concatStringsSep "$|^" skippedTests}$" ]
      else
        old.checkFlags;
  });
}

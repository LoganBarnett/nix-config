################################################################################
# Skip the one tramp-rpc server test that races the kernel.
#
# The test reads a PTY until the child exits.  Its test-only read helper
# returns at once when the PTY reports EOF.  Linux closes a dying process's
# descriptors before its parent can reap it, so under build load the test's
# read loop runs out before the reap lands.  The server itself never takes
# that path.  emacs-tramp-rpc fixed the helper upstream in 02b1045.  Drop this
# overlay once emacs-config's emacs-tramp-rpc pin passes that commit.
################################################################################
{ flake-inputs, system }:
final: prev: {
  tramp-rpc-server =
    flake-inputs.emacs-config.packages.${system}.tramp-rpc-server.overrideAttrs
      (old: {
        checkFlags = (old.checkFlags or [ ]) ++ [
          "--skip=pty_read_drains_output_larger_than_max_bytes_after_exit"
        ];
      });
}

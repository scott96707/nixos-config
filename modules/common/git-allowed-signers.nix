# Git's allowed-signers file for SSH commit signing, shared by every host.
#
# Without it, `git log --show-signature` can't verify SSH signatures locally
# ("gpg.ssh.allowedSignersFile needs to be configured"). GitHub verifies on
# its own side, so this only affects local verification.
#
# Each host signs with its own ~/.ssh/id_ed25519, so list every host's
# PUBLIC key here. A host missing from the list still signs fine; its
# commits just show as unverified locally. Key comments are dropped on
# purpose (they held a personal address); the trailing word is a label.
#
# Usage: import ../common/git-allowed-signers.nix { inherit pkgs; }
# returns a store path to pass as gpg.ssh.allowedSignersFile.
{ pkgs }:
let
  identity = import ./git-identity.nix;
  keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILYmkZ6qbZ6ACFeQRm2Pts2ofM/Zk42GUu1bYOcPkmDo nixos-desktop"
    # TODO: dp21, pi, macbook — paste each host's ~/.ssh/id_ed25519.pub
  ];
in
pkgs.writeText "git-allowed-signers" (
  pkgs.lib.concatMapStrings (k: "${identity.email} namespaces=\"git\" ${k}\n") keys
)

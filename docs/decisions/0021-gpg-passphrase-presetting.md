---
status: accepted
date: 2026-12-10
deciders: []
supersedes: []
superseded-by: []
---

# 0021: GPG passphrase handling on the desktop

## Context

The goal was to protect valuable GPG keys with strong, distinct passphrases
while keeping the user password easier to type for frequent authentication,
such as `sudo`. We explored storing the GPG passphrases in KWallet to avoid
repeated prompts while still clearing cached credentials when the desktop locks.
In the VM, `closeAllWallets` returned successfully but left `kdewallet`
unlocked. An explicit Secret Service `Lock` call changed its `Locked` property
to `true`. After password-based Plasma screen unlock, the wallet stayed locked
despite the KDE PAM wallet hooks being present. Opening the wallet at SDDM
login is a separate flow. Both `kwallet-pam` 6.8.3 and the checked upstream
revision (`6013e535`) leave reopening a wallet in an already running daemon
unimplemented.

[KDE #452442](https://bugs.kde.org/show_bug.cgi?id=452442) discusses wallet
unlock after autologin followed by immediate screen locking. It was closed as
a duplicate of [#346741](https://bugs.kde.org/show_bug.cgi?id=346741), an open
request primarily about automatically locking the screen after login. Neither
is an open ticket specifically for reopening an explicitly locked wallet.

## Decision

Keep the existing `pam-gnupg` setup. Do not adopt KWallet as a GPG passphrase
store or maintain a local KDE patch for automatic wallet reopening. The
maintenance and regression-testing burden in the authentication path is not
worth avoiding a separate prompt.

## Consequences

- A GPG key's passphrase must match the user's login password **only for
  automatic presetting**. Keys with distinct passphrases remain supported
  through interactive Pinentry.
- Using the same password trades away credential separation: disclosure of
  either password reveals the other. This is a convenience trade-off, not a
  security improvement.
- KWallet remains available for other uses; this decision concerns GPG
  passphrase handling only.

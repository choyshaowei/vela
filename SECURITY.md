# Security

## Report a problem

Please report security problems privately with
[GitHub's private form](https://github.com/choyshaowei/vela/security/advisories/new), not in a public issue, discussion or
pull request.

Include the version of Vela and macOS, the steps to reproduce it, and what someone could do with it. We'll reply there, keep
you updated, and credit you in the fix if you like. Vela is maintained in spare time, so a reply can take a few days.

## What matters most

- **The fan helper** (`FanHelper`, `App/FanHelperInstaller.swift` and `VelaSystem/Fans`). It runs as root, so anything that
  lets another app control it, or changes what gets installed, is serious.
- **Releases** that don't match their source or checksum.
- **Private data** leaving the Mac. Vela should only contact GitHub, and only when you check for updates.

## Supported versions

Only the latest release gets fixes.

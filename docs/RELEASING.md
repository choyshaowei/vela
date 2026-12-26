# Releasing Vela

For maintainers, and for anyone who publishes a fork. Contributors don't need any of this.

## Automatic releases

Merging a pull request into `main` is all it takes. [CI](../.github/workflows/ci.yml) runs the checks, reads the title of every
change since the last release, and publishes a new version if one of them calls for it:

| Title starts with | Example | Next version after 1.2.3 |
|---|---|---|
| `fix`, `perf` or `revert` | `fix(panel): line up the values` | 1.2.4 |
| `feat` | `feat(gpu): show power` | 1.3.0 |
| any type with `!` | `feat!: require macOS 27` | 2.0.0 |
| `docs`, `test`, `chore`, `ci`, `refactor` or `build` | `docs: explain widgets` | No release |

The version comes from the last tag, so there is no number to change in the project. Builds from Xcode keep the number in
`Config/Shared.xcconfig`. If a check fails, nothing is published.
People see the new version when they click **Check for Updates**.

To try the release build without publishing, open **Actions > CI > Run workflow** and leave "Publish" off. It builds
only when a change since the last release calls for a new version. Turn "Publish" on to release changes that are already on
`main`.

Try the app yourself before you merge a change to fan control, the installer or the panel, because no check covers those on
real hardware.

## Homebrew

[choyshaowei/homebrew-tap](https://github.com/choyshaowei/homebrew-tap) checks for a new release every three hours and
updates itself. To update it right away, open **Actions > Update Vela > Run workflow** there. GitHub turns off scheduled
workflows after 60 days without activity in a repository and emails the owner first, so turn it on again if that happens.

## Who can merge

- Anyone can open a pull request, but only people with write access can merge one.
- Every change to `main` goes through a pull request and needs approval from an owner listed in
  [CODEOWNERS](../.github/CODEOWNERS). New commits after an approval need a new one.
- The `test` and `title` checks must pass and every review comment must be resolved. Nobody can skip this.
- The repository owner can't approve their own pull request, so they choose **Merge without waiting for requirements to be
  met** instead. That skips only the approval.
- Published releases and their tags can't be changed, so fix a bad release with a new one.

## Build a release by hand

```sh
VELA_VERSION=1.2.3 scripts/release.sh
```

This builds `dist/Vela-1.2.3.zip` and its `.sha256` file, and publishes nothing. The app is ad-hoc signed, so people must
[allow it by hand](INSTALL.md#3-open-it-the-first-time). Automatic releases are built the same way.

## With an Apple certificate

A signed and notarized app opens without that step. It's for sharing outside the App Store, so there is no App Store review.

### Set up once

1. Join the [Apple Developer Program](https://developer.apple.com/programs/), which costs $99 a year.
2. Create a **Developer ID Application** certificate. Only the team's Account Holder can. In Xcode, go to
   Settings > Accounts, select your team, click Manage Certificates, then add it. Apple also describes
   [how to do it on the website](https://developer.apple.com/help/account/certificates/create-developer-id-certificates).
3. Check that the certificate is in your keychain, and copy its full name:

   ```sh
   security find-identity -v -p codesigning
   ```

4. Create an app-specific password at [account.apple.com](https://account.apple.com), then save it in your keychain. The
   command asks for the password, so it stays out of your shell history:

   ```sh
   xcrun notarytool store-credentials vela-notary --apple-id "you@example.com" --team-id "TEAMID"
   ```

Never commit certificates, passwords or `.p8` keys. Back up the certificate and its private key somewhere safe.

### Build, sign and notarize

```sh
VELA_SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
VELA_NOTARY_PROFILE=vela-notary \
VELA_VERSION=1.2.3 \
scripts/release.sh
```

The script signs the app, its widgets and the fan helper with the hardened runtime, sends them to Apple, waits for the
answer, attaches the ticket to the app, and makes the zip. A zip can't hold a ticket itself, so it's made last.

Check the result:

```sh
app=build/release/Build/Products/Release/Vela.app
xcrun stapler validate "$app"
spctl --assess --type execute --verbose "$app"
```

The second command should say `source=Notarized Developer ID`. If Apple rejects the app, read why with the ID that
`notarytool` printed:

```sh
xcrun notarytool log <submission-id> --keychain-profile vela-notary
```

Automatic releases don't sign with a certificate yet. To add that, store the certificate and the notary login as repository
secrets, and import them in the `release` job before it builds.

When releases are notarized, update the install steps in the README, `docs/INSTALL.md` and `.github/release-notes.md`. The fan helper
still asks for a password after each update, because Vela compares the installed helper with its own copy.

## Publishing a fork

1. Change `VELA_BUNDLE_ID` in `Config/Shared.xcconfig` and `Config/Debug.xcconfig`.
2. Replace `choyshaowei` and `vela` everywhere in `UpdateChecker.swift`, including `isTrusted`, and in
   `.github/workflows/ci.yml` and `.github/release-notes.md`.
3. Push a first tag, such as `v1.0.0`, because automatic releases count up from the last one.

Otherwise your app shares settings with Vela and looks for Vela's updates.

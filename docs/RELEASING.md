# Releasing Vela

For maintainers, and for anyone who publishes a fork. Contributors don't need any of this.

## Without a certificate

```sh
scripts/release.sh
```

This builds `dist/Vela-<version>.zip` and its `.sha256` file. The app is ad-hoc signed, so people must
[allow it by hand](INSTALL.md#3-open-it-the-first-time).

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

When releases are notarized, update the install steps in the README, `docs/INSTALL.md` and the release notes. The fan helper
still asks for a password after each update, because Vela compares the installed helper with its own copy.

## Publish a version

1. Set `MARKETING_VERSION` and raise `CURRENT_PROJECT_VERSION` in `Config/Shared.xcconfig`, and merge that to `main`.
2. Run the tests and `scripts/release.sh` on that commit.
3. Open the zip on a Mac and try it: menu bar, panel, Settings, a widget and fan control.
4. Tag and publish. Vela's update check reads the latest release, so the tag must be `v` and the version:

   ```sh
   git tag -a v1.2.3 -m "Vela 1.2.3" && git push origin v1.2.3
   gh release create v1.2.3 dist/Vela-1.2.3.zip dist/Vela-1.2.3.zip.sha256 --title "Vela 1.2.3" --generate-notes
   ```

## Publishing a fork

Change `VELA_BUNDLE_ID` in `Config/Shared.xcconfig` and `Config/Debug.xcconfig`, and the repository address in
`UpdateChecker.swift`. Otherwise your app shares settings with Vela and looks for Vela's updates.

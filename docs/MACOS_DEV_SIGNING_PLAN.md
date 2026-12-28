# macOS developer builds: stop the repeated keychain prompts

**Status: PROPOSAL, nothing built.** Written 2026-12-27.

## The problem

A local macOS build asks for the login password again after every rebuild ("wants to use your
confidential information stored in ..."), once per stored secret, although the operator chose
**Always Allow** the time before.

## The cause

The keychain ties an approval to the app's code signature.

- A build signed with a certificate is recognized by its bundle identifier and that certificate, which
  stay the same from build to build.
- An ad-hoc build (`codesign --sign -`) has no certificate, so it is recognized by the hash of that exact
  build. The next build has another hash, and to macOS it is another app.

Every build without `TR4W_MAC_SIGN=1` is ad-hoc signed, in `stage_package` of `tr4w/build/build-unix.sh`.

Measured on a development Mac, 2026-12-27:

- `codesign -d -r- "TR4W Dev.app"` gives `designated => cdhash H"..."`: the hash, not an identity.
- The access list of one secret held eight approvals of `TR4W Dev.app`. Only the newest matched.
- QK4, another program with the same signing, behaved the same way: one prompt per secret after a
  rebuild, and none when the same build was started again.

`uKeychainMac.pas` is not at fault and needs no change. Its header already describes this behavior.

## The change

One variable in `tr4w/build/build-unix.sh`: `TR4W_MAC_DEV_IDENTITY`, the name of a certificate to sign
local builds with. Unset, it means `-`, and the build does what it does today.

At the step headed "AN AD-HOC SIGNATURE OVER THE WHOLE BUNDLE, EVEN WITHOUT TR4W_MAC_SIGN", replace the
fixed `-`:

```sh
if [ "$OS" = darwin ]; then
   _devid=${TR4W_MAC_DEV_IDENTITY:--}
   if ! codesign --force --deep --sign "$_devid" "$bundle" 2>&1; then
      if [ "$_devid" != - ]; then
         say "  FAILED: could not sign the bundle as \"$_devid\"."
         record FAIL 'package' 'TR4W_MAC_DEV_IDENTITY is set and signing failed'
         return 1
      fi
      say '  WARNING: could not ad-hoc sign the whole bundle; Finder may show a generic icon.'
   fi
fi
```

Points to keep:

1. **One place is enough.** `--deep --force` signs the libraries in `Contents/Frameworks` again, so the
   earlier ad-hoc signing of each library can stay as it is.
2. **A named identity that fails must fail the stage.** Going on with the older signature would bring the
   prompts back without a word.
3. **`TR4W_MAC_SIGN=1` still wins.** `mac-sign.sh` runs after this step and signs everything again with the
   Developer ID. Release builds do not change, and CI must not set the new variable.
4. **No hardened runtime here.** Only notarization needs it.
5. **This does not make a build fit to share.** An Apple Development signature is for the developer's own
   Macs. Downloads still need the Developer ID signature and notarization.

`install_dev_bundle` needs no change: `ditto` keeps the signature.

## Setting up a Mac

1. In Xcode, open **Settings > Accounts**, add an Apple ID, then **Manage Certificates** and create an
   **Apple Development** certificate.
2. Run `security find-identity -v -p codesigning` and copy the full name. If two certificates share a
   name, use the 40-character fingerprint instead.
3. Build with it: `TR4W_MAC_DEV_IDENTITY="Apple Development: ..." sh tr4w/build/build-unix.sh`
4. Start the app and choose **Always Allow** one last time for each secret.

Do not put the certificate's name in the repository: it can contain a personal name or e-mail address.

## How to check it

- [ ] With the variable set, `codesign -d -r- "TR4W Dev.app"` shows an identifier and a certificate, not a
  `cdhash`, and `codesign --verify --deep --strict` passes.
- [ ] Approve once, rebuild after a source change, start: no prompt.
- [ ] With the variable unset, the build is ad-hoc signed as before.
- [ ] With a name that does not exist, the package stage fails and says why.
- [ ] Before a release: the existing item in [BENCH_QUEUE.md](BENCH_QUEUE.md), "Update to the next signed
  release and read". A later release with the same Developer ID should not prompt. That is how macOS is
  documented to work, and nobody has confirmed it here yet.

## Not known yet

- The change above has not been run. The repeated prompts and their cause were measured; the cure was not.
- What happens when the development certificate is renewed. Expect one more round of approvals.
- A developer build and an installed release are signed with different certificates, so each may need its
  own approval of the same secret.

## A related trap

An ad-hoc build copied over an installed release loses that release's approvals, and prompts. Keep
developer builds in `TR4W Dev.app`, which `install_dev_bundle` already does.

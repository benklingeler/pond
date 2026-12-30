# Runbook

| | |
| --- | --- |
| Runs on | The Macs of the people who install it. There is no server |
| Install | `brew install benklingeler/tap/pond`, from [homebrew-tap](https://github.com/benklingeler/homebrew-tap) |
| Version | `brew list --versions pond` |
| Settings | `defaults read com.benklingeler.pond` |
| Logs | Pond writes none. Crash reports are in the Console app under Crash Reports |
| Secrets | None. The release workflow uses the token that GitHub gives each run |
| Ask | [benklingeler](https://github.com/benklingeler) |

## Release

The version is `CFBundleShortVersionString` in `Info.plist`. It comes from the commits: a `fix` raises the last number, a `feat` the middle one, and a breaking change the first.

1. `scripts/check.sh` passes on `main`, and the working copy is clean.
2. Run `scripts/prepare-release.sh`. It needs [uv](https://docs.astral.sh/uv) and writes `CHANGELOG.md` and the versions on a branch of its own. Read the changelog and correct it if needed.
3. Push the branch, open a pull request and merge it. The workflow `release` then creates the tag and the release on GitHub.
4. Update Homebrew, as below. Until then, everyone still gets the old version.

### Homebrew

Get the checksum of the new source archive, here for 0.3.0:

```bash
curl -fsSL https://github.com/benklingeler/pond/archive/refs/tags/v0.3.0.tar.gz | shasum -a 256
```

Put the address and the checksum into `url` and `sha256` in `Formula/pond.rb` of [homebrew-tap](https://github.com/benklingeler/homebrew-tap). Try it in the local copy of the tap, then commit and push there:

```bash
cd "$(brew --repository benklingeler/tap)"
brew reinstall --build-from-source benklingeler/tap/pond
brew test benklingeler/tap/pond
```

Check: `brew update && brew upgrade pond` installs the new version.

## Go back

Revert the commit in `homebrew-tap` that raised the version, and push. New installs then get the version before. Whoever has the new one already goes back with:

```bash
brew update && brew reinstall benklingeler/tap/pond
```

Tag, release and saved settings stay.

## When something breaks

| Sign | Likely cause | What to do |
| --- | --- | --- |
| The desktop shows a plain gray or black picture | Pond ended without **Quit Pond**, or this space was not showing when it quit | Set your wallpaper again in System Settings |
| The pond stands still | The battery saver is on, or **Pause** is chosen | Click on the battery in the pond, or look into the duck menu |
| No weather | No town is set, or Open-Meteo did not answer. Pond asks again after 5 minutes | Set the town in **Settings…** |
| The next meeting is missing after an upgrade | The app was built again without a certificate, so macOS forgot the permission for the calendar | Allow it again in **Settings…** |
| The screen saver shows an old version | macOS keeps the old one loaded, or it was not copied again | Run `pond saver`, then log out and in |
| The release workflow finds no part for the version | `CHANGELOG.md` and `Info.plist` name different versions | Run `scripts/prepare-release.sh` instead of editing the version by hand |

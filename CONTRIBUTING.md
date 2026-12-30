# Contributing

Bug reports, ideas and pull requests are welcome. For a larger change, open an [issue](https://github.com/benklingeler/pond/issues) first. For a bug, name your macOS version and the version of Pond, which `brew list --versions pond` shows.

## Start

You need a Mac with Apple silicon, macOS 15 or later, the Xcode Command Line Tools and [Gitleaks](https://github.com/gitleaks/gitleaks).

```bash
scripts/setup.sh
scripts/install.sh
```

The setup turns on two Git hooks. One checks the commit message, the other looks for keys and tokens in what you commit. The second command builds Pond, replaces the one in `~/Applications` and starts it. To only build, run `scripts/build.sh`.

## Before a commit

```bash
scripts/check.sh
```

This checks the format, the documents and, if [ShellCheck](https://www.shellcheck.net) is installed, the scripts. Then it builds the app and the screen saver, and lets both draw without a window. `scripts/test.sh` runs only the build and the test, and `scripts/format.sh` fixes the format.

The formatter comes with Swift, so its version matters. `.swift-version` names the one that the checks use.

To see one state of the pond, build it and draw it into a picture:

```bash
.build/release/Pond --snapshot out.png night rain hungry
```

The words it knows are listed in `Sources/Pond/Snapshot.swift`.

[AGENTS.md](AGENTS.md) lists the folders, the rules and the traps, for people as much as for coding agents.

## Commits

`<type>(<scope>): <subject>`, for example `fix(ducks): let them sleep at night`. The types are feat, fix, docs, style, refactor, perf, test, build, ci, chore and revert. A `!` before the colon marks a breaking change, which here means that saved settings stop working. The changelog and the next version come from these messages.

## Pictures

```bash
scripts/media.sh
```

This draws the icon, the banner, the pictures of the README and the day in 30 seconds with the code of the app and made-up weather. It opens no window and needs [ffmpeg](https://ffmpeg.org). Commit only the pictures that had to change, because the video and the GIF are large.

## Security problems

Do not describe the problem in a public issue, because everyone can read it. Open an issue that only says you found one, and the maintainer will arrange a private way to send the details.

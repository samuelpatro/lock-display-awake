# lock-display-awake

macOS turns the display off shortly after you lock the Mac, whatever your display settings say. This background helper asks macOS to keep it on for up to 30 minutes after locking, only while on the charger. The Mac still locks immediately.

## Install

The repo is private, so sign in to GitHub first (`gh auth login`, then `gh auth setup-git`).

```sh
brew tap samuelpatro/lock-display-awake https://github.com/samuelpatro/lock-display-awake
brew install samuelpatro/lock-display-awake/lock-display-awake
brew services start lock-display-awake
```

It starts at login.

## Change the time

Applies from the next lock.

```sh
defaults write local.lock-display-awake minutes -int 15
```

## Uninstall

```sh
brew services stop lock-display-awake
brew uninstall lock-display-awake
brew untap samuelpatro/lock-display-awake
defaults delete local.lock-display-awake
```

## Check

After locking, its activity shows up in:

```sh
pmset -g log | grep LockDisplayAwake
```

## Release

Push a new tag, then set `tag` and `revision` in `Formula/lock-display-awake.rb` and push that.

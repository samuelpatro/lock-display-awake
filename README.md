# lock-display-awake

Keeps your Mac's display on after you lock it.

macOS turns the display off soon after you lock, whatever your display settings say. This small background helper keeps it on for 30 minutes while you're on the charger. Your Mac still locks immediately.

## Install

Needs Apple's Command Line Tools (`xcode-select --install`).

```sh
brew install samuelpatro/tap/lock-display-awake
brew services start lock-display-awake
```

It starts at login from then on.

## Change the time

In minutes, from the next lock:

```sh
defaults write lock-display-awake minutes -int 15
```

## Good to know

- On battery it does nothing. Unplug while locked and it stops, plug back in and it continues.
- Closing the lid still puts the Mac to sleep.
- No window, no menu bar icon, no network access.

To see when it was active:

```sh
pmset -g log | grep LockDisplayAwake
```

## Uninstall

```sh
brew services stop lock-display-awake
brew uninstall lock-display-awake
```

## Performance test

Checks CPU, wakeups, memory, leaks and reaction time. Takes about 30 seconds, needs the charger, and doesn't lock your screen:

```sh
./tests/perf.sh
```

## License

[MIT](LICENSE)

# lock-display-awake

macOS turns the display off shortly after you lock the Mac, whatever your display settings say. This background helper asks macOS to keep it on for up to 30 minutes after locking, only while on the charger. The Mac still locks immediately.

## Install

Needs the Xcode Command Line Tools (`xcode-select --install`).

```sh
./install.sh      # 30 minutes
./install.sh 15   # any other number of minutes
```

Run it again to update or change the time. It starts at login.

## Uninstall

```sh
./uninstall.sh
```

## Check

While the Mac is locked, or afterwards, its activity shows up in:

```sh
pmset -g log | grep LockDisplayAwake
```

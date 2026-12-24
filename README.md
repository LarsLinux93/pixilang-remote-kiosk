# Pixilang Remote Kiosk

Push a [Pixilang](https://warmplace.ru/soft/pixilang/) program with Git and see it fullscreen on a Linux box a few seconds later. Screenshots and logs come back the same way.

- Starts at boot, with OpenGL and without a desktop or window manager
- Edit on any computer with Git; no extra software needed there
- Works without internet once installed

Made by [LarsLinux93](https://github.com/LarsLinux93). This is an unofficial project; Pixilang itself is made by Alexander Zolotov.

## Requirements

A Linux box with a screen, systemd, glibc, X.Org and an SSH server, and no desktop login screen. The installer picks Pixilang's build for ARM or x86, 32 or 64 bit.

| System | Packages |
|---|---|
| Debian, Ubuntu | `git openssh-server python3 xserver-xorg-core libgl1-mesa-dri libegl1 libgles2 libx11-6 libxrandr2 libsdl2-2.0-0 libasound2t64` (older releases: `libasound2`) |
| Fedora | `git openssh-server python3 xorg-x11-server-Xorg mesa-dri-drivers mesa-libEGL libglvnd-gles libX11 libXrandr SDL2 alsa-lib` |
| Arch | `git openssh python xorg-server mesa libglvnd libx11 libxrandr sdl2-compat alsa-lib` |

Developed on 64-bit ARM with Debian 13. **Other systems are untested**, and the Fedora and Arch package names are a starting point. Reports are welcome.

## Install

On the box, in a copy of this repository:

    ./install.sh --check
    sudo ./install.sh --key ~/.ssh/authorized_keys

`--check` changes nothing and lists what is missing. `--key` takes a file with the SSH public keys that may push. The example allows everyone who can already log in to your account with a key.

The installer downloads Pixilang from its official site and verifies its checksum. If the download has moved, pass a zip of the same version with `--pixilang FILE`.

## Use

On your computer, with the box's name or IP address in place of `kiosk.local`:

    git clone kiosk@kiosk.local:visuals.git

Edit `main.pixi`, commit and push. The clone's own README covers screenshots, logs and VS Code.

## What it sets up

| What | Where |
|---|---|
| User `kiosk`, with SSH access for Git only | `/home/kiosk` |
| Your program's repository | `/home/kiosk/visuals.git` |
| Pixilang and helper scripts | `/opt/pixilang-kiosk` |
| Services | `pixilang-display`, `pixilang-visuals`, `pixilang-debug`, `pixilang-reload` |

The kiosk replaces the login prompt on the box's screen. SSH is not affected.

**Security:** Pixilang programs can run system commands, so anyone who can push can run code on the box as the `kiosk` user. That user has no password and no sudo rights. Only add keys of people you trust.

## Troubleshooting

    systemctl status pixilang-display pixilang-visuals
    sudo journalctl -b -u pixilang-display -u pixilang-visuals

## Update and remove

Run `sudo ./install.sh` again to update. `sudo ./install.sh --uninstall` removes everything except the `kiosk` user and its programs.

## License

[MIT](LICENSE), the same license Pixilang uses. [GitHub's licensing guide](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/licensing-a-repository) explains why a public repository should have one: without a license, others have no permission to use, change or share the code.

Pixilang itself is not included here. The installer puts its license files in `/opt/pixilang-kiosk/license`.

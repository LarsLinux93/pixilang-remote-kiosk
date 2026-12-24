#!/bin/sh
# Install, update or remove pixilang-remote-kiosk. See README.md.
set -eu

version=3.8.6f
url=https://warmplace.ru/soft/pixilang/pixilang-$version.zip
sha256=9ae85db1226396a46ae5110ef360db7873c3054a29e70002d6272dea84c3a64d

user=kiosk
home=/home/$user
prefix=/opt/pixilang-kiosk
units="pixilang-display.service pixilang-visuals.service pixilang-debug.service pixilang-reload.service pixilang-reload.path"
source=$(cd "$(dirname "$0")" && pwd)

usage() {
    cat <<USAGE
Usage: ./install.sh [--check | --uninstall] [--key FILE] [--pixilang ZIP]

  --check         check the requirements and change nothing (no root needed)
  --uninstall     remove everything except the kiosk user and its programs
  --key FILE      allow the SSH public keys in FILE to push
  --pixilang ZIP  use a downloaded Pixilang $version zip instead of fetching it

Run it again at any time to update.
USAGE
}
die() { echo "Error: $*" >&2; exit 1; }
need_root() { [ "$(id -u)" = 0 ] || die "please run this with sudo"; }
as_kiosk() { runuser -u "$user" -- env HOME="$home" "$@"; }

action=install key='' zip=''
while [ $# -gt 0 ]; do
    case $1 in
        --check) action=check ;;
        --uninstall) action=uninstall ;;
        --key) [ $# -ge 2 ] || die "--key needs a file"; key=$2; shift ;;
        --pixilang) [ $# -ge 2 ] || die "--pixilang needs a file"; zip=$2; shift ;;
        -h|--help) usage; exit ;;
        *) usage >&2; exit 2 ;;
    esac
    shift
done

if [ "$action" = uninstall ]; then
    need_root
    for unit in $units; do
        systemctl disable --now "$unit" 2>/dev/null || true
        rm -f "/etc/systemd/system/$unit"
    done
    systemctl daemon-reload
    rm -rf "$prefix"
    systemctl start getty@tty1.service || true
    echo "Removed. The user '$user' and its programs in $home were kept."
    exit
fi

# --- Check everything before changing anything ------------------------------

[ -d /run/systemd/system ] || die "this system doesn't run systemd"
missing=''
for tool in git git-shell python3 ldd stdbuf timeout runuser useradd; do
    PATH=$PATH:/usr/sbin:/sbin command -v $tool >/dev/null || missing="$missing $tool"
done
[ -x /usr/bin/Xorg ] || missing="$missing Xorg"
[ -z "$missing" ] || die "missing:$missing (package names are in README.md)"

if systemctl -q is-enabled display-manager.service 2>/dev/null; then
    die "a desktop login screen is enabled and would compete for the display"
fi
if [ -n "$key" ]; then
    grep -Eq '^[^#]*(ssh-|ecdsa-|sk-)[^ ]* AAAA' "$key" || die "no SSH public key found in $key"
fi
# This installer's own user can be told by its Git-only login shell.
if id "$user" >/dev/null 2>&1 && ! getent passwd "$user" | grep -q ":$home:.*/git-shell\$"; then
    die "a user named '$user' already exists and wasn't made by this installer"
fi

case $(uname -m)-$(getconf LONG_BIT) in
    aarch64-64) build=linux_arm64 ;;
    x86_64-64) build=linux_x86_64 ;;
    aarch64-32|armv*) build=linux_arm ;;
    x86_64-32|i?86-*) build=linux_x86 ;;
    *) die "Pixilang has no build for $(uname -m)" ;;
esac

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
python3 - "$url" "$sha256" "$build" "$tmp" "$zip" <<'PY'
import hashlib, io, os, shutil, sys, urllib.request, zipfile
url, sha256, build, tmp, local = sys.argv[1:]
print("Reading " + local if local else "Downloading " + url)
with (open(local, "rb") if local else urllib.request.urlopen(url, timeout=60)) as f:
    data = f.read()
if hashlib.sha256(data).hexdigest() != sha256:
    sys.exit("Error: the Pixilang zip doesn't match the expected checksum")
top = "pixilang/pixilang3/"
os.mkdir(tmp + "/license")
with zipfile.ZipFile(io.BytesIO(data)) as z:
    for name in z.namelist():
        if name == top + "bin/" + build + "/pixilang":
            target = tmp + "/pixilang"
        elif name.startswith(top + "docs/license/") and not name.endswith("/"):
            target = tmp + "/license/" + os.path.basename(name)
        else:
            continue
        with z.open(name) as src, open(target, "wb") as dst:
            shutil.copyfileobj(src, dst)
PY
chmod 755 "$tmp/pixilang"
libs=$(ldd "$tmp/pixilang" 2>&1) || die "this system can't run Pixilang's $build build: $libs"
if echo "$libs" | grep -q 'not found'; then
    echo "$libs" | grep 'not found' >&2
    die "Pixilang needs the libraries above (package names are in README.md)"
fi
echo "All requirements are met ($build)."
[ "$action" = install ] || exit 0

# --- Install ----------------------------------------------------------------

need_root

[ -z "$key" ] || key=$(realpath "$key")
cd /  # the kiosk user may not be able to read the current folder

# SSH access for Git only: no shell and no password.
if ! id "$user" >/dev/null 2>&1; then
    useradd --create-home --home-dir "$home" --shell "$(command -v git-shell)" "$user"
    usermod --password '*' "$user"
fi
for group in video render; do
    if getent group $group >/dev/null; then usermod --append --groups $group "$user"; fi
done

install -d -m 755 "$prefix" "$prefix/bin" "$prefix/license"
install -m 755 "$source"/bin/* "$prefix/bin/"
install -m 755 "$tmp/pixilang" "$prefix/pixilang"
install -m 644 "$tmp"/license/* "$prefix/license/"
for unit in $units; do install -m 644 "$source/systemd/$unit" /etc/systemd/system/; done

if [ -n "$key" ]; then
    as_kiosk mkdir -p -m 700 "$home/.ssh"
    as_kiosk touch "$home/.ssh/authorized_keys"
    as_kiosk chmod 600 "$home/.ssh/authorized_keys"
    grep -E '^[^#]*(ssh-|ecdsa-|sk-)[^ ]* AAAA' "$key" | while IFS= read -r line; do
        as_kiosk grep -qxF -- "$line" "$home/.ssh/authorized_keys" ||
            printf '%s\n' "$line" | as_kiosk tee -a "$home/.ssh/authorized_keys" >/dev/null
    done
fi

# The repository is created once; later runs never change its contents.
repo=$home/visuals.git
as_kiosk mkdir -p "$home/live"
as_kiosk touch "$home/reload"
if [ ! -d "$repo" ]; then
    as_kiosk git init -q --bare "$repo"
    as_kiosk git --git-dir="$repo" symbolic-ref HEAD refs/heads/main
    as_kiosk git --git-dir="$repo" config receive.denyNonFastForwards true
    as_kiosk git --git-dir="$repo" config receive.denyDeletes true
fi
if ! as_kiosk git --git-dir="$repo" rev-parse -q --verify refs/heads/main >/dev/null; then
    cp -R "$source/starter" "$tmp/starter"
    chown -R "$user" "$tmp"
    as_kiosk git -C "$tmp/starter" --git-dir="$repo" --work-tree=. add --all .
    as_kiosk git -C "$tmp/starter" --git-dir="$repo" --work-tree=. \
        -c user.name=Kiosk -c user.email=kiosk@localhost commit -q -m "Add display test"
fi
as_kiosk ln -sf "$prefix/bin/post-receive" "$repo/hooks/post-receive"
as_kiosk git -C "$home/live" --git-dir="$repo" --work-tree=. checkout -q -f main

systemctl daemon-reload
systemctl enable -q pixilang-display.service pixilang-visuals.service pixilang-reload.path
systemctl restart pixilang-display.service pixilang-visuals.service pixilang-reload.path

echo "Done. Clone your program with:"
echo "  git clone $user@$(uname -n).local:visuals.git"
[ -s "$home/.ssh/authorized_keys" ] || echo "Nobody can push yet: run this again with --key FILE."

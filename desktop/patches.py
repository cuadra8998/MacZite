#!/usr/bin/env python3
"""MacZite's patches to the Tahoe installer checkout (src/ folder).

Usage: patches.py <checkout>/src

Each patch replaces one exact snippet. Patches are idempotent: an already
applied patch is skipped, and a snippet that no longer exists (e.g. after a
Tahoe update) stops the install with a clear message instead of guessing.
"""
import pathlib
import sys

TRASH = "offline/plasmoids/org.kde.mac-tahoe-liquid-kde.trashcan/contents/ui/main.qml"

PATCHES = [
    # Atomic Fedora (Bazzite): /home is a symlink to /var/home and the passwd
    # entry says /home/<user>. Tahoe's owned-assets code refuses any path that
    # goes through a symlink, so resolve the user's home to its real path.
    ("scripts/cli.py", "/home -> /var/home",
     "user_home = pwd.getpwuid(sudo_uid).pw_dir",
     "user_home = os.path.realpath(pwd.getpwuid(sudo_uid).pw_dir)  # MacZite: /home is a symlink on atomic Fedora"),

    # The boot splash is built into the MacZite image (initramfs); the
    # installer's own dracut rebuild into /boot fails on Bazzite.
    ("scripts/installer_choices.py", "no boot splash on Bazzite",
     "nautilus_bookmarks=True, plymouth=True,",
     "nautilus_bookmarks=True, plymouth=False,"),  # no inline comment: the line continues

    # macOS keeps the black pointer in dark mode; Tahoe switches to a white one.
    ("scripts/theme_switch.py", "black cursor in dark mode",
     'laf, icon, cursor = LAF_DARK, "MacTahoeLiquidKde-Icons-dark", "MacTahoeLiquidKde-Dark"',
     'laf, icon, cursor = LAF_DARK, "MacTahoeLiquidKde-Icons-dark", "MacTahoeLiquidKde"'),

    # Privacy: no "recent apps" section in the Dock (it lists recently used apps).
    ("offline/plasmoids/org.kde.mac-tahoe-liquid-kde.dockseparator/contents/ui/main.qml",
     "no recent apps in the Dock",
     "for (let row = 0; row < history.count && result.length < 3; ++row) {",
     "for (let row = 0; row < history.count && result.length < 0; ++row) {  // MacZite: no recent apps"),

    # Trash: count trash records (info/*.trashinfo) like file managers do.
    # Counting raw files/ entries kept the icon "full" forever when an
    # orphaned item without a .trashinfo record was left behind.
    (TRASH, "Trash state follows real trash records",
     '"ls -1A \\"$HOME/.local/share/Trash/files/\\" 2>/dev/null | wc -l"',
     '"ls -1A \\"$HOME/.local/share/Trash/info/\\" 2>/dev/null | grep -c \'\\\\.trashinfo$\'"  // MacZite: count trash records like file managers do'),

    # Trash: macOS plays a sound when the Trash is emptied.
    (TRASH, "empty-trash sound (command)",
     "    property bool containsAcceptableDrag: false\n",
     "    property bool containsAcceptableDrag: false\n"
     "    // MacZite: macOS plays a sound when the Trash is emptied.\n"
     "    readonly property string emptySoundCmd: \"sh -c 't=$(kreadconfig6 --file kdeglobals --group Sounds --key Theme); "
     "f=\\\"$HOME/.local/share/sounds/$t/stereo/trash-empty.oga\\\"; "
     "if [ -f \\\"$f\\\" ]; then pw-play \\\"$f\\\"; else canberra-gtk-play -i trash-empty; fi'\"\n"),
    # About This Mac: bundle the laptop picture used by MacZite's AboutWindow.qml.
    ("offline/plasmoids/org.kde.mac.tahoe.liquid.globalmenu/CMakeLists.txt",
     "About This Mac laptop picture",
     "        qml/about-computer.svg\n",
     "        qml/about-computer.svg\n        qml/about-laptop.svg\n"),

    (TRASH, "empty-trash sound (trigger)",
     "                if (n !== root.trashCount) {\n                    root.trashCount = n;\n",
     "                if (n !== root.trashCount) {\n"
     "                    if (root.trashCount > 0 && n === 0) {\n"
     "                        executable.exec(root.emptySoundCmd);  // MacZite\n"
     "                    }\n"
     "                    root.trashCount = n;\n"),
]


OVERRIDES = pathlib.Path(__file__).resolve().parent / "tahoe-overrides"


def apply_overrides(root: pathlib.Path) -> None:
    """Copy MacZite's replacement files (tahoe-overrides/, laid out like
    Tahoe's src/) over the checkout, for changes too large for a snippet."""
    if not OVERRIDES.is_dir():
        return
    for source in sorted(OVERRIDES.rglob("*")):
        if not source.is_file():
            continue
        target = root / source.relative_to(OVERRIDES)
        data = source.read_bytes()
        if target.is_file() and target.read_bytes() == data:
            continue
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
        print(f"==> Replaced: {source.relative_to(OVERRIDES)}")


def main() -> int:
    root = pathlib.Path(sys.argv[1])
    apply_overrides(root)
    for name, label, old, new in PATCHES:
        path = root / name
        text = path.read_text()
        if new in text:
            continue
        if old not in text:
            print(f"MacZite: could not apply patch '{label}' to {name}", file=sys.stderr)
            return 1
        path.write_text(text.replace(old, new, 1))
        print(f"==> Patched installer: {label}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

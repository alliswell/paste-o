# Paste-O

A small Mac menu bar app that remembers what you copied and pastes it as plain text.

![Copying a styled headline, opening the Paste-O list, pasting it as plain text, then pinning an address](docs/demo.gif)

**⇧⌥⌘V** opens the list. Press **1–9** to paste that item. Or use **↑ ↓** and **return**. **← →** shows older items, **esc** closes.

**P** pins the selected item, or unpins it. Pins sit above recent copies, keep their number, and survive a quit. They are saved unencrypted in the app's preferences, so don't pin passwords.

It keeps the last 45 pieces of text. Recent copies live in memory only, so quitting clears them. Copies that password managers mark as private are never kept. Images are ignored.

## Install

Needs macOS 13 or later and Apple's command line tools (`xcode-select --install`).

    scripts/build-app.sh
    cp -R dist/Paste-O.app /Applications/
    open /Applications/Paste-O.app

On first launch macOS asks for **Accessibility** access. Paste-O needs it to press ⌘V for you. Without it, picking an item still puts plain text on the clipboard, and you press ⌘V yourself.

By default the build has no developer certificate, so macOS treats each one as a new app. After updating, remove Paste-O from the Accessibility list and add it again. If you have a signing certificate, pass its name or hash and the permission carries over between builds:

    SIGN_IDENTITY="Apple Development: …" scripts/build-app.sh

## Good to know

⇧⌥⌘V is also "Paste and Match Style" in many Mac apps. While Paste-O runs, it opens the list instead.

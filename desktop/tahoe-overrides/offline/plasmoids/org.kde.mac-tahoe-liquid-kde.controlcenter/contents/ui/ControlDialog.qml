// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.mac.tahoe.launcher as Native

PlasmaCore.Dialog {
    id: popup
    required property var surfaces
    type: PlasmaCore.Dialog.AppletPopup
    flags: Qt.WindowStaysOnTopHint
    backgroundHints: PlasmaCore.Dialog.NoBackground
    hideOnWindowDeactivate: true

    // The theme supplies the base colour in both modes.
    property Native.GlassSettings inkSettings: Native.GlassSettings { window: popup }
    readonly property bool adaptiveForeground: inkSettings.dynamicTinting
    // When false, the whole window takes pointer input (not only the glass islands).
    property bool inputOnGlassOnly: true
    // While Control Center animates, every label keeps the colour it had:
    // working it out again samples the glass, and the glass changes every
    // frame of the animation. One fresh pass happens when it settles.
    property bool inkFrozen: false
    property var inkCache: new Map()
    function foregroundFor(item, base, runBounds = null, run = -1) {
        if (!adaptiveForeground) return base;
        if (inkFrozen) {
            const kept = inkCache.get(item);
            return kept !== undefined ? kept : base;
        }
        const colour = resolveForeground(item, base, runBounds, run);
        inkCache.set(item, colour);
        return colour;
    }
    function resolveForeground(item, base, runBounds, run) {
        let tile = item;
        while (tile && tile.fillColor === undefined) tile = tile.parent;
        return Native.AdaptiveContrast.resolve(glass, item, base, tile?.fillColor ?? "transparent",
                mainItem.contrastProfile ?? "controlcenter.tile", tile, glass.window?.contentItem, item.Kirigami.Theme.textColor,
                undefined, undefined, "transparent", runBounds, run);
    }
    property Native.ControlGlass glass: Native.ControlGlass {
        window: popup
        surfaces: popup.surfaces
        maskWindow: popup.inputOnGlassOnly
    }
}

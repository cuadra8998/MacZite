// SPDX-License-Identifier: GPL-3.0-or-later
// A macOS settings page: centred column of grouped rows.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.ScrollablePage {
    id: page
    required property var host
    default property alias content: column.data
    readonly property bool dark: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark

    // Plasma scripting helper: run, parse JSON printed by the script.
    function plasma(script) {
        const out = host.plasmaScript(script);
        try { return JSON.parse(out); } catch (e) { return null; }
    }

    ColumnLayout {
        id: column
        width: Math.min(page.width - 32, 560)
        x: (page.width - width) / 2
        spacing: 6
    }
}

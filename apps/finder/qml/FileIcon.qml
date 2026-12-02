// SPDX-License-Identifier: GPL-3.0-or-later
// A file's picture: its preview when there is one (images, videos, PDFs),
// otherwise its type icon.
import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: root
    property url url
    property string iconName
    property bool preview: true
    // Only types that have previews: pictures, videos, PDFs and documents.
    property string mimeType
    readonly property bool previewable: /^(image|video)\//.test(mimeType)
        || /pdf|postscript|opendocument|officedocument|epub|comicbook/.test(mimeType)
    Image {
        id: thumb
        anchors.fill: parent
        visible: root.preview && root.previewable && status === Image.Ready
        // Large pictures come straight from the file, sharp at any size;
        // everything else uses KIO's (cached) previews.
        readonly property bool direct: root.width > 200 && /^image\/(png|jpeg|webp|gif|bmp)/.test(root.mimeType)
        source: !(root.preview && root.previewable && root.width >= 32) ? ""
            : direct ? root.url : "image://thumb/" + root.url
        sourceSize: direct ? Qt.size(root.width * 2, root.height * 2) : Qt.size(256, 256)
        asynchronous: true
        cache: true
        fillMode: Image.PreserveAspectFit
        smooth: true
    }
    Kirigami.Icon {
        anchors.fill: parent
        visible: !thumb.visible
        source: root.iconName || "text-x-generic"
    }
}

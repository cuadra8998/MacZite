/*
    MacZite Genie - a macOS-style genie minimize effect for KWin.

    Based on KWin's Magic Lamp effect (icon/panel detection and plumbing):
    SPDX-FileCopyrightText: 2008 Martin Gräßlin <mgraesslin@kde.org>
    SPDX-FileCopyrightText: 2026 MacZite contributors

    SPDX-License-Identifier: GPL-2.0-or-later

    How the macOS genie differs from Magic Lamp
    -------------------------------------------
    The window's two side edges become smooth S-curves (a funnel) that run
    from the window's top corners down to the edges of the dock icon. The
    animation has two phases:

      1. Bend:  the funnel forms; the window does not move, but the parts of
                it closer to the dock already narrow along the funnel.
      2. Pour:  the window slides down through the funnel into the icon,
                bottom first, accelerating, and is squeezed to the icon's
                width as it passes the narrow end.

    Everything is computed in a canonical frame where the dock is *below*
    the window; Top/Left/Right docks are mapped into that frame and back.
*/

#include "genie.h"
#include "effect/effecthandler.h"

#include <KConfigGroup>
#include <KSharedConfig>

#include <algorithm>
#include <cmath>

using namespace std::chrono_literals;

namespace KWin
{

namespace
{

qreal clamp01(qreal v)
{
    return std::clamp(v, 0.0, 1.0);
}

// Smooth S-curve used for the funnel sides (zero slope at both ends).
qreal smootherstep(qreal t)
{
    t = clamp01(t);
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0);
}

qreal easeInOutSine(qreal t)
{
    return -(std::cos(M_PI * clamp01(t)) - 1.0) / 2.0;
}

qreal easeInCubic(qreal t)
{
    t = clamp01(t);
    return t * t * t;
}

qreal lerp(qreal a, qreal b, qreal t)
{
    return a + (b - a) * t;
}

} // namespace

GenieEffect::GenieEffect()
{
    reconfigure(ReconfigureAll);
    connect(effects, &EffectsHandler::windowAdded, this, &GenieEffect::slotWindowAdded);
    connect(effects, &EffectsHandler::windowDeleted, this, &GenieEffect::slotWindowDeleted);

    const auto windows = effects->stackingOrder();
    for (EffectWindow *window : windows) {
        slotWindowAdded(window);
    }

    setVertexSnappingMode(RenderGeometry::VertexSnappingMode::None);
}

bool GenieEffect::supported()
{
    return OffscreenEffect::supported() && effects->animationsSupported();
}

void GenieEffect::reconfigure(ReconfigureFlags)
{
    KSharedConfig::Ptr config = KSharedConfig::openConfig(QStringLiteral("kwinrc"));
    config->reparseConfiguration(); // the shared instance may predate our settings
    const KConfigGroup group = config->group(QStringLiteral("Effect-maczite_genie"));
    const int ms = group.readEntry("AnimationDuration", 500);
    m_duration = animationTime(std::chrono::milliseconds(ms > 0 ? ms : 500));
    m_curvePhase = std::clamp(group.readEntry("CurvePhase", 0.38), 0.1, 0.7);
}

void GenieEffect::prePaintScreen(ScreenPrePaintData &data)
{
    data.mask |= PAINT_SCREEN_WITH_TRANSFORMED_WINDOWS;
    effects->prePaintScreen(data);
}

void GenieEffect::prePaintWindow(RenderView *view, EffectWindow *w, WindowPrePaintData &data)
{
    auto it = m_animations.find(w);
    if (it != m_animations.end()) {
        (*it).timeLine.advance(view);
        data.setTransformed();
    }
    effects->prePaintWindow(view, w, data);
}

// Same icon/panel detection as Magic Lamp.
GenieEffect::IconPosition GenieEffect::iconPosition(EffectWindow *w, Rect &icon) const
{
    const Rect geo = w->frameGeometry().toRect();
    IconPosition position = Bottom;

    if (!icon.isValid()) {
        // No icon geometry: minimize toward the cursor / nearest edge.
        QPoint pt = cursorPos().toPoint();
        if (geo.contains(pt)) {
            pt = QPoint(geo.center().x(), geo.bottom());
            position = Bottom;
        } else if (pt.y() < geo.y()) {
            position = Top;
        } else if (pt.x() < geo.x()) {
            position = Left;
        } else if (pt.x() > geo.right()) {
            position = Right;
        } else {
            position = Bottom;
        }
        icon = Rect(pt, QSize(0, 0));
        return position;
    }

    EffectWindow *panel = nullptr;
    const auto stackingOrder = effects->stackingOrder();
    for (EffectWindow *window : stackingOrder) {
        if (window->isDock() && window->frameGeometry().intersects(icon)) {
            panel = window;
            break;
        }
    }

    if (panel) {
        const RectF windowScreen = effects->clientArea(ScreenArea, w);
        if (panel->width() >= panel->height()) {
            position = icon.verticalCenter() <= windowScreen.verticalCenter() ? Top : Bottom;
        } else {
            position = icon.horizontalCenter() <= windowScreen.horizontalCenter() ? Left : Right;
        }
        if (panel->isHidden()) {
            const RectF panelScreen = effects->clientArea(ScreenArea, panel);
            switch (position) {
            case Bottom:
                icon.moveTop(panelScreen.y() + panelScreen.height());
                break;
            case Top:
                icon.moveTop(panelScreen.y() - icon.height());
                break;
            case Left:
                icon.moveLeft(panelScreen.x() - icon.width());
                break;
            case Right:
                icon.moveLeft(panelScreen.x() + panelScreen.width());
                break;
            }
        }
    } else {
        const RectF iconScreen = effects->clientArea(ScreenArea, icon.topLeft());
        const RectF rect = iconScreen.intersected(icon);
        if (rect.left() == iconScreen.left()) {
            position = Left;
        } else if (rect.right() == iconScreen.right()) {
            position = Right;
        } else if (rect.top() == iconScreen.top()) {
            position = Top;
        } else {
            position = Bottom;
        }
    }
    return position;
}

void GenieEffect::apply(EffectWindow *w, int mask, WindowPaintData &data, WindowQuadList &quads)
{
    Q_UNUSED(mask)
    Q_UNUSED(data)
    auto it = m_animations.constFind(w);
    if (it == m_animations.constEnd()) {
        return;
    }

    // 0 = normal, 1 = fully minimized
    const qreal progress = (*it).timeLine.value();
    const Rect geo = w->frameGeometry().toRect();
    Rect icon = w->iconGeometry().toRect();
    const IconPosition position = iconPosition(w, icon);

    const qreal W = geo.width();
    const qreal H = geo.height();
    if (W <= 0 || H <= 0) {
        return;
    }

    // Icon in window-local coordinates.
    const qreal iconX = icon.x() - geo.x();
    const qreal iconY = icon.y() - geo.y();
    const qreal iconW = std::max<qreal>(icon.width(), 1.0);
    const qreal iconH = std::max<qreal>(icon.height(), 1.0);

    // Canonical frame: dock below. Cw/Ch = window size in that frame,
    // [cx0, cx1] = icon span across, cy/ch = icon top / thickness along.
    qreal Cw, Ch, cx0, cx1, cy, ch;
    switch (position) {
    case Bottom:
        Cw = W, Ch = H;
        cx0 = iconX, cx1 = iconX + iconW, cy = iconY, ch = iconH;
        break;
    case Top:
        Cw = W, Ch = H;
        cx0 = iconX, cx1 = iconX + iconW, cy = H - (iconY + iconH), ch = iconH;
        break;
    case Right:
        Cw = H, Ch = W;
        cx0 = iconY, cx1 = iconY + iconH, cy = iconX, ch = iconW;
        break;
    case Left:
    default:
        Cw = H, Ch = W;
        cx0 = iconY, cx1 = iconY + iconH, cy = W - (iconX + iconW), ch = iconW;
        break;
    }

    // Distance from the window's top edge to the icon; the funnel spans it.
    const qreal funnelLength = std::max(cy, 1.0);

    // Phase 1 (bend) and phase 2 (pour).
    const qreal bend = easeInOutSine(progress / m_curvePhase);
    const qreal pour = easeInCubic((progress - m_curvePhase) / (1.0 - m_curvePhase));
    // How far the bottom of the window leads the top while pouring.
    const qreal lag = 0.85;

    // Fine vertical subdivision keeps the curved sides smooth; a few
    // columns keep the texture from shearing inside each trapezoid.
    quads = quads.makeRegularGrid(12, std::clamp(int(Ch / 12.0), 24, 90));

    auto toCanon = [&](qreal x, qreal y, qreal &X, qreal &Y) {
        switch (position) {
        case Bottom:
            X = x, Y = y;
            break;
        case Top:
            X = x, Y = H - y;
            break;
        case Right:
            X = y, Y = x;
            break;
        case Left:
        default:
            X = y, Y = W - x;
            break;
        }
    };
    auto fromCanon = [&](qreal X, qreal Y, qreal &x, qreal &y) {
        switch (position) {
        case Bottom:
            x = X, y = Y;
            break;
        case Top:
            x = X, y = H - Y;
            break;
        case Right:
            x = Y, y = X;
            break;
        case Left:
        default:
            x = W - Y, y = X;
            break;
        }
    };

    for (WindowQuad &quad : quads) {
        for (int i = 0; i < 4; ++i) {
            qreal X, Y;
            toCanon(quad[i].x(), quad[i].y(), X, Y);

            const qreal u = clamp01(X / Cw); // across
            const qreal v = clamp01(Y / Ch); // along, 0 = edge far from dock

            // Pour: rows nearer the dock start earlier and arrive first.
            const qreal rowPour = clamp01(pour * (1.0 + lag) - (1.0 - v) * lag);
            const qreal targetY = cy + v * ch;
            const qreal newY = lerp(Y, targetY, rowPour);

            // Funnel sides at this height (fixed in space, shaped by `bend`).
            const qreal f = smootherstep(newY / funnelLength) * bend;
            const qreal left = lerp(0.0, cx0, f);
            const qreal right = lerp(Cw, cx1, f);
            const qreal newX = lerp(left, right, u);

            qreal x, y;
            fromCanon(newX, newY, x, y);
            quad[i].setX(x);
            quad[i].setY(y);
        }
    }
}

void GenieEffect::postPaintScreen()
{
    auto it = m_animations.begin();
    while (it != m_animations.end()) {
        if ((*it).timeLine.done()) {
            unredirect(it.key());
            it = m_animations.erase(it);
        } else {
            ++it;
        }
    }
    effects->addRepaintFull();
    effects->postPaintScreen();
}

void GenieEffect::slotWindowAdded(EffectWindow *w)
{
    connect(w, &EffectWindow::minimizedChanged, this, [this, w]() {
        if (w->isMinimized()) {
            slotWindowMinimized(w);
        } else {
            slotWindowUnminimized(w);
        }
    });
}

void GenieEffect::slotWindowDeleted(EffectWindow *w)
{
    m_animations.remove(w);
}

void GenieEffect::startAnimation(EffectWindow *w, TimeLine::Direction direction)
{
    if (effects->activeFullScreenEffect()) {
        return;
    }

    GenieAnimation &animation = m_animations[w];
    if (animation.timeLine.running()) {
        animation.timeLine.toggleDirection();
    } else {
        animation.visibleRef = EffectWindowVisibleRef(w, EffectWindow::PAINT_DISABLED_BY_MINIMIZE);
        animation.timeLine.setDirection(direction);
        animation.timeLine.setDuration(m_duration);
        animation.timeLine.setEasingCurve(QEasingCurve::Linear);
    }

    redirect(w);
    effects->addRepaintFull();
}

void GenieEffect::slotWindowMinimized(EffectWindow *w)
{
    startAnimation(w, TimeLine::Forward);
}

void GenieEffect::slotWindowUnminimized(EffectWindow *w)
{
    startAnimation(w, TimeLine::Backward);
}

bool GenieEffect::isActive() const
{
    return !m_animations.isEmpty();
}

} // namespace KWin

#include "moc_genie.cpp"

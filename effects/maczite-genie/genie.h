/*
    MacZite Genie - a macOS-style genie minimize effect for KWin.

    Based on KWin's Magic Lamp effect:
    SPDX-FileCopyrightText: 2008 Martin Gräßlin <mgraesslin@kde.org>
    SPDX-FileCopyrightText: 2026 MacZite contributors

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include "effect/effectwindow.h"
#include "effect/offscreeneffect.h"
#include "effect/timeline.h"

namespace KWin
{

struct GenieAnimation
{
    EffectWindowVisibleRef visibleRef;
    TimeLine timeLine;
};

class GenieEffect : public OffscreenEffect
{
    Q_OBJECT

public:
    GenieEffect();

    void reconfigure(ReconfigureFlags) override;
    void prePaintScreen(ScreenPrePaintData &data) override;
    void prePaintWindow(RenderView *view, EffectWindow *w, WindowPrePaintData &data) override;
    void postPaintScreen() override;
    bool isActive() const override;

    int requestedEffectChainPosition() const override
    {
        return 50;
    }

    static bool supported();

protected:
    void apply(EffectWindow *window, int mask, WindowPaintData &data, WindowQuadList &quads) override;

public Q_SLOTS:
    void slotWindowAdded(KWin::EffectWindow *w);
    void slotWindowDeleted(KWin::EffectWindow *w);
    void slotWindowMinimized(KWin::EffectWindow *w);
    void slotWindowUnminimized(KWin::EffectWindow *w);

private:
    enum IconPosition {
        Top,
        Bottom,
        Left,
        Right,
    };

    IconPosition iconPosition(EffectWindow *w, Rect &icon) const;
    void startAnimation(EffectWindow *w, TimeLine::Direction direction);

    std::chrono::milliseconds m_duration;
    qreal m_curvePhase = 0.38; // share of the animation spent bending the window
    QHash<EffectWindow *, GenieAnimation> m_animations;
};

} // namespace KWin

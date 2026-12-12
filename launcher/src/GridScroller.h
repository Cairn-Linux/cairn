// SPDX-License-Identifier: Apache-2.0
#pragma once

#include "WheelRows.h"

#include <QElapsedTimer>
#include <QObject>
#include <QQmlEngine>

// Decides which rows of the tile grid are on screen (ADR-0015). The grid is
// flat; when there are more rows than fit, the window slides by whole rows
// so the focused tile is never off screen, and never further than that. A
// wheel notch, or two fingers moved about a centimetre on a touchpad, moves
// the focus one row, so wheel, touchpad and keys scroll the same way.
class GridScroller : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(int columns READ columns WRITE setColumns NOTIFY columnsChanged)
    // Whole rows the window shows at once.
    Q_PROPERTY(int visibleRows READ visibleRows WRITE setVisibleRows NOTIFY visibleRowsChanged)
    Q_PROPERTY(int count READ count WRITE setCount NOTIFY countChanged)
    Q_PROPERTY(int currentIndex READ currentIndex WRITE setCurrentIndex NOTIFY currentIndexChanged)
    // The decision: the row at the top of the window.
    Q_PROPERTY(int firstRow READ firstRow NOTIFY firstRowChanged)
    Q_PROPERTY(int rows READ rows NOTIFY rowsChanged)
    // More rows than the window shows, so the grid scrolls and the next row peeks.
    Q_PROPERTY(bool scrolls READ scrolls NOTIFY rowsChanged)

public:
    explicit GridScroller(QObject* parent = nullptr);

    int columns() const;
    void setColumns(int columns);
    int visibleRows() const;
    void setVisibleRows(int rows);
    int count() const;
    void setCount(int count);
    int currentIndex() const;
    void setCurrentIndex(int index);
    int firstRow() const;
    int rows() const;
    bool scrolls() const;

    // The index the focus moves to for one wheel event, as WheelHandler
    // gives it: a row down or up for each row the scrolling completes
    // (WheelRows), staying put at the ends.
    Q_INVOKABLE int indexAfterWheel(int angleDeltaY, int pixelDeltaY, Qt::ScrollPhase phase);

signals:
    void columnsChanged();
    void visibleRowsChanged();
    void countChanged();
    void currentIndexChanged();
    void firstRowChanged();
    void rowsChanged();

private:
    void follow();
    int rowOf(int index) const;
    // One row down or up from `index`; `index` itself at the end.
    int indexOneRowFrom(int index, bool down) const;

    int m_columns = 3;
    int m_visibleRows = 2;
    int m_count = 0;
    int m_currentIndex = 0;
    int m_firstRow = 0;
    WheelRows m_wheelRows;
    // Started with the scroller: tells WheelRows when each wheel event came.
    QElapsedTimer m_clock;
};

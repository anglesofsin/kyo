// SPDX-License-Identifier: BSD-2-Clause
import QtQuick

Item {
    id: list
    required property var shell
    required property var tabs
    property bool horizontal: false
    implicitWidth: horizontal ? content.implicitWidth : 0
    implicitHeight: content.implicitHeight
    height: implicitHeight
    function synchronize() {
        const records = tabs || [];
        const wanted = new Set(records.map(t => String(t.id)));
        for (let i = rows.count - 1; i >= 0; --i)
            if (!wanted.has(rows.get(i).key)) rows.remove(i);
        for (let i = 0; i < records.length; ++i) {
            const key = String(records[i].id);
            const serialized = JSON.stringify(records[i]);
            let previous = i;
            while (previous < rows.count && rows.get(previous).key !== key) ++previous;
            if (previous === rows.count) rows.insert(i, {key: key, serialized: serialized});
            else {
                if (previous !== i) rows.move(previous, i, 1);
                if (rows.get(i).serialized !== serialized) {
                    rows.setProperty(i, "serialized", serialized);
                }
            }
        }
    }
    onTabsChanged: synchronize()
    Component.onCompleted: synchronize()
    ListModel { id: rows }
    Grid {
        id: content
        columns: list.horizontal ? Math.max(1, rows.count) : 1
        width: list.horizontal ? implicitWidth : parent.width
        spacing: list.shell.metrics.rowGap
        Repeater {
            model: rows
            delegate: TabRow {
                required property string serialized
                width: list.horizontal ? 180 : content.width
                shell: list.shell
                tab: JSON.parse(serialized)
            }
        }
    }
}

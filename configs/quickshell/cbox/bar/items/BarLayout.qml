import qs.bar

// THE list of bar items. To add one: create bar/items/<Name>Item.qml (its root
// is a BarItem, see bar/BarItem.qml) and add one line to the group it belongs in.
// Order is the order on the bar, left to right. Nothing else needs to change.
//
// The inlays between the groups and the clock (the crown, in the middle) are the
// bar's own (bar/Bar.qml).
Bar {
    left: [
        WorkspacesItem {},
        DriftItem {},
        AgentStatusItem {}
    ]

    center: [
        ClockItem {}
    ]

    right: [
        NowPlayingItem {},
        SysStatItem {},
        TrayItem {},
        WakeItem {},
        AudioItem {},
        CaptureItem {},
        NotificationsItem {},
        SettingsItem {}
    ]
}

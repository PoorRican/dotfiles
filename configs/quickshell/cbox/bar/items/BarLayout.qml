import qs.bar

// THE list of bar items. To add one: create bar/items/<Name>Item.qml (its root
// is a BarItem, see bar/BarItem.qml) and add one line to the group it belongs in.
// Order is the order on the bar, left to right. Nothing else needs to change.
//
// The `// reserved` lines mark where the items of the next wave go.
Bar {
    left: [
        ClockItem {},
        BarSeparator {},
        WorkspacesItem {},
        BarSeparator {},
        DriftItem {}
    ]

    center: [
        NowPlayingItem {}
    ]

    right: [
        TrayItem {},
        CaptureItem {},
        AudioItem {},
        SysStatItem {},
        AgentStatusItem {},
        NotificationsItem {},
        SettingsItem {}
    ]
}

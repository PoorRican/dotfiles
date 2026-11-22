import qs.settings

// THE list of settings sections. To add one: create settings/sections/<Name>Section.qml
// (its root is a SettingsSection) and add one line here. The order is the order
// of the section list in the settings drop-down.
SectionHost {
    LookSection {}
    AudioSection {}
    AgentsSection {}
    DisplaySection {}
    NotificationsSection {}
}

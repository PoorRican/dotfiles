import QtQuick
import Quickshell
import Quickshell.Io

// IPC for the drop-downs, so keys can open them:
//
//   quickshell ipc -c cbox call dropdown open calendar
//   quickshell ipc -c cbox call dropdown toggle settings
//   quickshell ipc -c cbox call dropdown close calendar
//   quickshell ipc -c cbox call dropdown closeAll
//   quickshell ipc -c cbox call dropdown list
//
// Not named `show`: the CLI parses `ipc call <target> show` as the `ipc show`
// subcommand. Opening one closes the one that was open.
Scope {
    IpcHandler {
        target: "dropdown"

        // Opens `name`. False (and a warning in the log) for an unknown name.
        function open(name: string): bool {
            return DropDowns.open(name);
        }

        // Closes `name` if it is the open drop-down; a different open one stays open.
        // True when `name` was open and is now closed.
        function close(name: string): bool {
            const wasOpen = DropDowns.current === name;
            DropDowns.closeIf(name);
            return wasOpen;
        }

        // Closes whichever drop-down is open.
        function closeAll(): void {
            DropDowns.close();
        }

        // Opens `name`, or closes it if it is the open one. True when `name` is open afterwards.
        function toggle(name: string): bool {
            return DropDowns.toggle(name);
        }

        // Names of all drop-downs, space separated.
        function list(): string {
            return DropDowns.names.join(" ");
        }

        // Name of the open drop-down, "" when none is.
        function current(): string {
            return DropDowns.current;
        }
    }
}

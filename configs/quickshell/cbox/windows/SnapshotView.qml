import Quickshell.Wayland

// One captured frame of a window: Quickshell's ScreencopyView in still-image
// mode, kept in a file of its own so offscreen tests can swap it for a stand-in
// (a compositor is the only thing that can fill a real one).
//
// `captureSource` takes a Quickshell.Wayland Toplevel (HyprlandToplevel.wayland).
// The compositor must support hyprland-toplevel-export-v1. `hasContent` turns
// true when a frame has arrived; `sourceSize` is then the window's size in pixels;
// `captureFrame()` asks for a frame.
ScreencopyView {
    live: false
    paintCursor: false
}

//@ pragma UseQApplication
import Quickshell
import Quickshell.Io
import QtQuick

import "./services"

Scope {
    IpcHandler {
        target: "vram"
        function toggle(): void { SharedState.toggleVramSavingMode() }
        function enable(): void { SharedState.enterVramSavingMode() }
        function disable(): void { SharedState.exitVramSavingMode() }
        function status(): bool { return SharedState.vramSavingMode }
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void {
            var p = SharedState.getFocusedPanels()
            if (p && p.launcher) p.launcher.toggleLauncher()
        }
        function open(): void {
            var p = SharedState.getFocusedPanels()
            if (p && p.launcher) p.launcher.openLauncher()
        }
        function close(): void {
            var p = SharedState.getFocusedPanels()
            if (p && p.launcher) p.launcher.closeLauncher()
        }
    }

    IpcHandler {
        target: "cliphist"
        function toggle(): void {
            var p = SharedState.getFocusedPanels()
            if (!p || !p.cliphist) return
            if (p.cliphist.expanded) p.cliphist.closeMenu()
            else if (!SharedState.vramSavingMode) p.cliphist.openMenu()
        }
    }

    IpcHandler {
        target: "rbw"
        function toggle(): void {
            var p = SharedState.getFocusedPanels()
            if (!p || !p.rbw) return
            if (p.rbw.expanded) p.rbw.closeMenu()
            else if (!SharedState.vramSavingMode) p.rbw.openMenu()
        }
    }

    IpcHandler {
        target: "sysmon"
        function toggle(): void {
            var p = SharedState.getFocusedPanels()
            if (!p || !p.sysmon) return
            if (p.sysmon.expanded) p.sysmon.expanded = false
            else if (!SharedState.vramSavingMode) p.sysmon.expanded = true
        }
    }

    IpcHandler {
        target: "savedmenu"
        function toggle(): void {
            var p = SharedState.getFocusedPanels()
            if (!p || !p.savedmenu) return
            if (p.savedmenu.expanded) p.savedmenu.closeMenu()
            else if (!SharedState.vramSavingMode) p.savedmenu.openMenu()
        }
        function add(): void {
            var p = SharedState.getFocusedPanels()
            if (p && p.savedmenu) p.savedmenu.triggerAddClipboard()
        }
    }

    IpcHandler {
        target: "notifications"
        function toggle(): void {
            var p = SharedState.getFocusedPanels()
            if (!p || !p.notifications) return
            if (p.notifications.isManuallyOpen) p.notifications.isManuallyOpen = false
            else if (!SharedState.vramSavingMode) p.notifications.isManuallyOpen = true
        }
        function open(): void {
            var p = SharedState.getFocusedPanels()
            if (p && p.notifications && !SharedState.vramSavingMode) p.notifications.isManuallyOpen = true
        }
        function close(): void {
            var p = SharedState.getFocusedPanels()
            if (p && p.notifications) p.notifications.isManuallyOpen = false
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: Component {
            Bar {}
        }
    }
}

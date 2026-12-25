**Files copied and pasted, or dropped, between the Mac and a device that is a Mac too (2026-12-25, this fork).**

- ⌘V on the device's Mac: its offer says `clipboard` (`FileTransfer`), FileHub keeps the files in a folder of their own in Sill's caches
  (the newest two such folders stay), HostClipboard writes them to the pasteboard with Sill's mark, and only then `done` goes: the device
  sends its ⌘V after it.
- ⌘C here: HostClipboard sees a copy of files and FileHub tells the device their names and sizes (`copied`; a folder's
  is added up for at most a second, else 0). No byte goes until the device
  asks (`takeCopied`); they go then as its pick's do, a folder as a .zip. Such a device is not sent the names as text any more.
- `drop` (docs/files-plan.md §7.4): FileDrop starts a dragging session from a small panel beside the point and lets go there; devices' input
  waits meanwhile. `droppedInto` names the app; `dropRefused` says why the files stayed in Downloads › Sill.
- Said by `WindowList.fileClipboard` 1 (Share clipboard and Share files on, not locked) and `Hello.fileClipboard` 1. A device or a host
  without them sees nothing new.

`Tests/checks/file-hub` has the clipboard's two ways and the drop's order, `file-drop` what a point lands on. A synthetic host drops nothing
(`dropRefused` "dryRun").

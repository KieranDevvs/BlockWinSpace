# BlockWinSpace

Stops Windows from switching your keyboard layout when you press a shortcut by accident.

- **Win+Space** (and Win+Shift+Space) is swallowed by a tiny background program. The Win key by itself and every other Win shortcut work as normal. The Start menu does not pop open.
- **Alt+Shift** and **Ctrl+Shift** language switching is set to "Not assigned".

Extra layouts can stay installed or be loaded by apps, for example games that load the US layout themselves. You just can't switch to them by accident any more.

## Install

Double-click **`install.cmd`**, or run:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

You don't need admin rights or any downloads. The installer:

1. Builds `BlockWinSpace.exe` from [`src/BlockWinSpace.cs`](src/BlockWinSpace.cs) using the C# compiler that comes with Windows.
2. Installs it to `%LOCALAPPDATA%\Programs\BlockWinSpace` and adds a `BlockWinSpace` scheduled task that starts it at sign-in. It also starts the program straight away.
3. Turns off the Alt+Shift / Ctrl+Shift hotkeys right away, no sign-out needed. It saves your previous values first.

Options:
- `-KeepHotkeys`: block only Win+Space and leave Alt+Shift alone.
- `-InstallDir <path>`: install somewhere else.

Run the installer again at any time to update or repair.

## Uninstall

Double-click **`uninstall.cmd`**, or run `uninstall.ps1`. It removes the task, the program and its folder. It also puts the hotkeys back to what they were before you installed.

## Notes

- It uses about 20 MB of RAM and no CPU while idle. It is a low-level keyboard hook (`WH_KEYBOARD_LL`) that only looks at Win+Space.
- Windows doesn't let normal programs block keys sent to windows that run as administrator. While one of those is in front, Win+Space still works.
- You can also change the hotkeys by hand in *Settings → Time & language → Typing → Advanced keyboard settings → Input language hot keys*.

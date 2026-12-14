// BlockWinSpace - swallows Win+Space (and Win+Shift+Space) so Windows can't switch input language with it.
// Everything else, including the Win key on its own, passes through untouched.
// Runs with no window. To stop it: end "BlockWinSpace" in Task Manager, or remove the sign-in task.
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

static class BlockWinSpace
{
    const int WH_KEYBOARD_LL = 13;
    const int WM_KEYDOWN = 0x100, WM_KEYUP = 0x101, WM_SYSKEYDOWN = 0x104, WM_SYSKEYUP = 0x105;
    const int VK_SPACE = 0x20, VK_LWIN = 0x5B, VK_RWIN = 0x5C;
    const int VK_MASK = 0xE8;          // unassigned key: tells the shell "Win was used in a combo", so Start doesn't open
    const uint KEYEVENTF_KEYUP = 0x2;
    const uint LLKHF_INJECTED = 0x10;

    [StructLayout(LayoutKind.Sequential)]
    struct KBDLLHOOKSTRUCT { public int vkCode; public int scanCode; public uint flags; public uint time; public IntPtr extra; }
    delegate IntPtr HookProc(int nCode, IntPtr wParam, IntPtr lParam);

    [DllImport("user32.dll", SetLastError = true)] static extern IntPtr SetWindowsHookEx(int id, HookProc fn, IntPtr mod, uint tid);
    [DllImport("user32.dll")] static extern bool UnhookWindowsHookEx(IntPtr h);
    [DllImport("user32.dll")] static extern IntPtr CallNextHookEx(IntPtr h, int n, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
    [DllImport("kernel32.dll")] static extern IntPtr GetModuleHandle(string name);

    static IntPtr hook = IntPtr.Zero;
    static HookProc proc = Callback;   // kept in a field so the GC never collects it
    static bool lwin, rwin, spaceSwallowed;

    static IntPtr Callback(int nCode, IntPtr wParam, IntPtr lParam)
    {
        if (nCode >= 0)
        {
            var k = (KBDLLHOOKSTRUCT)Marshal.PtrToStructure(lParam, typeof(KBDLLHOOKSTRUCT));
            int msg = wParam.ToInt32();
            bool down = msg == WM_KEYDOWN || msg == WM_SYSKEYDOWN;
            bool up = msg == WM_KEYUP || msg == WM_SYSKEYUP;
            if (k.vkCode != VK_MASK)   // ignore only our own mask key; injected Win+Space (remote tools, macros) is blocked too
            {
                if (k.vkCode == VK_LWIN) lwin = down ? true : (up ? false : lwin);
                if (k.vkCode == VK_RWIN) rwin = down ? true : (up ? false : rwin);
                if (k.vkCode == VK_SPACE)
                {
                    if (down && (lwin || rwin))
                    {
                        if (!spaceSwallowed)
                        {   // mask the Win key so releasing it doesn't pop the Start menu
                            keybd_event(VK_MASK, 0, 0, UIntPtr.Zero);
                            keybd_event(VK_MASK, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
                        }
                        spaceSwallowed = true;
                        return (IntPtr)1;   // swallow
                    }
                    if (up && spaceSwallowed) { spaceSwallowed = false; return (IntPtr)1; }
                }
            }
        }
        return CallNextHookEx(hook, nCode, wParam, lParam);
    }

    [STAThread]
    static void Main(string[] args)
    {
        bool created;
        using (var mutex = new Mutex(true, @"Local\BlockWinSpace_SingleInstance", out created))
        {
            if (!created) return;   // already running
            using (var cur = Process.GetCurrentProcess())
                hook = SetWindowsHookEx(WH_KEYBOARD_LL, proc, GetModuleHandle(cur.MainModule.ModuleName), 0);
            if (hook == IntPtr.Zero) return;
            Application.Run();      // message loop keeps the hook alive
            UnhookWindowsHookEx(hook);
        }
    }
}

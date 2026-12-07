using System;
using System.Runtime.InteropServices;

public static class LuaHost {
    const string DLL = "lua51.dll";
    [DllImport(DLL, CallingConvention = CallingConvention.Cdecl)] static extern IntPtr luaL_newstate();
    [DllImport(DLL, CallingConvention = CallingConvention.Cdecl)] static extern void luaL_openlibs(IntPtr L);
    [DllImport(DLL, CallingConvention = CallingConvention.Cdecl)] static extern int luaL_loadfile(IntPtr L, string f);
    [DllImport(DLL, CallingConvention = CallingConvention.Cdecl)] static extern int lua_pcall(IntPtr L, int nargs, int nres, int errfunc);
    [DllImport(DLL, CallingConvention = CallingConvention.Cdecl)] static extern IntPtr lua_tolstring(IntPtr L, int idx, IntPtr len);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern bool SetDllDirectory(string p);

    public static string Run(string pobDir, string script) {
        SetDllDirectory(pobDir);
        Environment.CurrentDirectory = pobDir;
        IntPtr L = luaL_newstate();
        luaL_openlibs(L);
        int r = luaL_loadfile(L, script);
        if (r == 0) r = lua_pcall(L, 0, 0, 0);
        if (r != 0) return "LUA ERROR: " + Marshal.PtrToStringAnsi(lua_tolstring(L, -1, IntPtr.Zero));
        return "OK";
    }
}

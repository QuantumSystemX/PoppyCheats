#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <Windows.h>

#include <cwchar>
#include <iterator>
#include <string>

namespace
{
    constexpr wchar_t kLogDirectory[] = L"PoppyCheats";
    constexpr wchar_t kLogFileName[] = L"bootstrap.log";

    std::wstring GetLogPath()
    {
        wchar_t localAppData[MAX_PATH]{};
        const DWORD length = GetEnvironmentVariableW(
            L"LOCALAPPDATA",
            localAppData,
            static_cast<DWORD>(std::size(localAppData))
        );

        if (length == 0 || length >= std::size(localAppData))
            return {};

        std::wstring directory = localAppData;
        directory += L"\\";
        directory += kLogDirectory;
        CreateDirectoryW(directory.c_str(), nullptr);

        std::wstring path = directory;
        path += L"\\";
        path += kLogFileName;
        return path;
    }

    void WriteLog(const wchar_t* message)
    {
        const std::wstring path = GetLogPath();
        if (path.empty())
        {
            OutputDebugStringW(message);
            OutputDebugStringW(L"\n");
            return;
        }

        HANDLE file = CreateFileW(
            path.c_str(), FILE_APPEND_DATA,
            FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr,
            OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr
        );

        if (file == INVALID_HANDLE_VALUE)
        {
            OutputDebugStringW(message);
            OutputDebugStringW(L"\n");
            return;
        }

        SYSTEMTIME time{};
        GetLocalTime(&time);

        wchar_t line[512]{};
        const int length = swprintf_s(
            line, std::size(line),
            L"[%04u-%02u-%02u %02u:%02u:%02u] %s\r\n",
            time.wYear, time.wMonth, time.wDay,
            time.wHour, time.wMinute, time.wSecond, message
        );

        if (length > 0)
        {
            DWORD written = 0;
            WriteFile(file, line,
                static_cast<DWORD>(length * sizeof(wchar_t)),
                &written, nullptr);
        }

        CloseHandle(file);
    }

}

extern "C" __declspec(dllexport) void PoppyCheatsBootstrap_Initialize() noexcept
{
    try
    {
        WriteLog(L"PoppyCheatsBootstrap 0.1.21 initialized.");
        WriteLog(L"Bootstrap diagnostic only: the UE4SS Lua mod is the actual game integration.");
    }
    catch (...)
    {
        OutputDebugStringW(L"PoppyCheatsBootstrap initialization failed.\n");
    }
}

BOOL APIENTRY DllMain(HMODULE module, DWORD reason, LPVOID)
{
    if (reason == DLL_PROCESS_ATTACH)
        DisableThreadLibraryCalls(module);

    // Keep DllMain loader-lock safe: no thread creation, file I/O, or heap-heavy work here.
    return TRUE;
}

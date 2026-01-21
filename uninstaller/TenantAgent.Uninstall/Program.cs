using Microsoft.Win32;
using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.ServiceProcess;
using System.Text;
using System.Threading;

class Program
{
    private const string UpgradeCode = "{D9B8E6C7-ABCD-4321-8888-111122223333}";
    private const string PASSWORD_HASH = "556062553bf8fd1b3a295bbc956975943f33f3228b63446df12a75c0144d57db";

    static int Main(string[] args)
    {
        try
        {
            bool silent = args.Length > 0 && args[0].Equals("/quiet", StringComparison.OrdinalIgnoreCase);

            // Double-click friendly: prompt for password if not silent
            if (!silent)
            {
                Console.Write("Enter uninstall password: ");
                string password = ReadHiddenInput();

                if (!VerifyPassword(password))
                {
                    Console.WriteLine("\n❌ Invalid password. Uninstall aborted.");
                    PauseForUser();
                    return 1;
                }

                Console.WriteLine("\n✅ Password verified.");
            }

            string baseDir = AppContext.BaseDirectory;
            string agentctlPath = Path.Combine(baseDir, "agentctl.exe");
            string tenantAgentService = "tenant-agent";

            // Stop any running processes first
            foreach (var procName in new[] { "tenant-agent", "agentctl" })
            {
                foreach (var p in Process.GetProcessesByName(procName))
                {
                    try
                    {
                        Console.WriteLine($"Stopping process {p.ProcessName} ({p.Id})...");
                        p.Kill();
                        p.WaitForExit();
                    }
                    catch { }
                }
            }

            // Stop/remove service if exists
            if (ServiceExists(tenantAgentService))
            {
                Console.WriteLine($"Stopping service \"{tenantAgentService}\"...");
                RunProcess(Path.Combine(baseDir, "nssm.exe"), $"stop {tenantAgentService}", silent);

                Console.WriteLine($"Removing service \"{tenantAgentService}\"...");
                RunProcess(Path.Combine(baseDir, "nssm.exe"), $"remove {tenantAgentService} confirm", silent);
            }
            else
            {
                Console.WriteLine($"Service \"{tenantAgentService}\" not found. Skipping service removal.");
            }

            // Run agentctl uninstall if present
            if (File.Exists(agentctlPath))
            {
                Console.WriteLine("Running agentctl uninstall...");
                RunProcess(agentctlPath, silent ? "uninstall /quiet" : "uninstall", silent);
            }

            // MSI fallback
            string? productCode = FindProductCodeByUpgradeCode(UpgradeCode);
            if (!string.IsNullOrEmpty(productCode))
            {
                Console.WriteLine("Running MSI uninstall...");
                RunProcess("msiexec.exe", $"/x {productCode} /qb", silent);
            }
            else
            {
                Console.WriteLine("Tenant Agent MSI not found. Skipping MSI uninstall.");
            }

            // Deferred folder cleanup
            string tenantAgentFolder = baseDir.TrimEnd('\\');
            if (Directory.Exists(tenantAgentFolder))
            {
                try
                {
                    Console.WriteLine($"Scheduling folder cleanup: {tenantAgentFolder}");
                    ScheduleFolderDeletion(tenantAgentFolder);
                }
                catch (Exception ex)
                {
                    Console.Error.WriteLine("❌ Folder cleanup failed: " + ex.Message);
                }
            }

            Console.WriteLine("\n✅ Uninstall completed successfully.");
            PauseForUser();
            return 0;
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("❌ Uninstall failed: " + ex.Message);
            PauseForUser();
            return 1;
        }
    }

    private static void PauseForUser()
    {
        // Keep console window open when double-clicked
        Console.WriteLine("\nPress any key to exit...");
        Console.ReadKey(intercept: true);
    }

    private static void ScheduleFolderDeletion(string folderPath)
    {
        string cmd = $"/C timeout /T 3 /NOBREAK >nul && rmdir /S /Q \"{folderPath}\"";
        var psi = new ProcessStartInfo
        {
            FileName = "cmd.exe",
            Arguments = cmd,
            CreateNoWindow = true,
            UseShellExecute = false
        };
        Process.Start(psi);
    }

    private static bool ServiceExists(string serviceName)
    {
        try
        {
            using var sc = new ServiceController(serviceName);
            var status = sc.Status;
            return true;
        }
        catch
        {
            return false;
        }
    }

    private static int RunProcess(string fileName, string arguments, bool silent)
    {
        var psi = new ProcessStartInfo
        {
            FileName = fileName,
            Arguments = arguments,
            UseShellExecute = false,
            RedirectStandardOutput = !silent,
            RedirectStandardError = !silent,
            CreateNoWindow = silent
        };

        using var proc = Process.Start(psi);
        if (!silent)
        {
            proc.OutputDataReceived += (s, e) => { if (e.Data != null) Console.WriteLine(e.Data); };
            proc.ErrorDataReceived += (s, e) => { if (e.Data != null) Console.Error.WriteLine(e.Data); };
            proc.BeginOutputReadLine();
            proc.BeginErrorReadLine();
        }

        proc.WaitForExit();
        return proc.ExitCode;
    }

    private static string? FindProductCodeByUpgradeCode(string upgradeCode)
    {
        string compressed = CompressGuid(upgradeCode);
        string[] roots =
        {
            @"SOFTWARE\Microsoft\Windows\CurrentVersion\Installer\UpgradeCodes",
            @"SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Installer\UpgradeCodes"
        };

        foreach (var root in roots)
        {
            using var key = Registry.LocalMachine.OpenSubKey(root + "\\" + compressed);
            if (key == null) continue;

            return key.GetValueNames()
                      .Select(DecompressGuid)
                      .FirstOrDefault();
        }
        return null;
    }

    private static string CompressGuid(string guid)
    {
        guid = guid.Trim('{', '}').ToUpperInvariant();
        return Reverse(guid[..8]) +
               Reverse(guid.Substring(8, 4)) +
               Reverse(guid.Substring(12, 4)) +
               Swap(guid.Substring(16, 4)) +
               Swap(guid.Substring(20));
    }

    private static string DecompressGuid(string guid)
    {
        return "{" +
               Reverse(guid[..8]) + "-" +
               Reverse(guid.Substring(8, 4)) + "-" +
               Reverse(guid.Substring(12, 4)) + "-" +
               Swap(guid.Substring(16, 4)) + "-" +
               Swap(guid.Substring(20)) +
               "}";
    }

    private static string Reverse(string s) =>
        string.Concat(Enumerable.Range(0, s.Length / 2)
        .Select(i => s.Substring(s.Length - (i + 1) * 2, 2)));

    private static string Swap(string s) =>
        string.Concat(Enumerable.Range(0, s.Length / 2)
        .Select(i => s.Substring(i * 2 + 1, 1) + s.Substring(i * 2, 1)));

    private static bool VerifyPassword(string password)
    {
        using var sha = SHA256.Create();
        var hash = sha.ComputeHash(Encoding.UTF8.GetBytes(password));
        string hashString = BitConverter.ToString(hash).Replace("-", "").ToLowerInvariant();
        return hashString == PASSWORD_HASH;
    }

    private static string ReadHiddenInput()
    {
        var sb = new StringBuilder();
        while (true)
        {
            var key = Console.ReadKey(intercept: true);
            if (key.Key == ConsoleKey.Enter) break;
            if (key.Key == ConsoleKey.Backspace && sb.Length > 0)
            {
                sb.Length--;
                continue;
            }
            sb.Append(key.KeyChar);
        }
        return sb.ToString();
    }
}

using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Text;
using System.Windows.Forms;

[assembly: AssemblyTitle("Nexo Torrent")]
[assembly: AssemblyDescription("Cliente BitTorrent open source de desempenho extremo")]
[assembly: AssemblyProduct("Nexo Torrent")]
[assembly: AssemblyVersion("1.1.2.0")]
[assembly: AssemblyFileVersion("1.1.2.0")]

internal static class Program
{
    private static string QuoteArg(string arg)
    {
        if (string.IsNullOrEmpty(arg))
        {
            return "\"\"";
        }
        if (arg.IndexOfAny(new[] { ' ', '\t', '\n', '\v', '"' }) < 0)
        {
            return arg;
        }
        var sb = new StringBuilder();
        sb.Append('"');
        int backslashes = 0;
        for (int i = 0; i < arg.Length; i++)
        {
            char c = arg[i];
            if (c == '\\')
            {
                backslashes++;
            }
            else if (c == '"')
            {
                sb.Append('\\', backslashes * 2 + 1);
                sb.Append('"');
                backslashes = 0;
            }
            else
            {
                if (backslashes > 0)
                {
                    sb.Append('\\', backslashes);
                    backslashes = 0;
                }
                sb.Append(c);
            }
        }
        if (backslashes > 0)
        {
            sb.Append('\\', backslashes * 2);
        }
        sb.Append('"');
        return sb.ToString();
    }

    [STAThread]
    private static int Main(string[] args)
    {
        string rootDir = AppDomain.CurrentDomain.BaseDirectory.TrimEnd(
            Path.DirectorySeparatorChar,
            Path.AltDirectorySeparatorChar
        );
        string desktopDir = Path.Combine(rootDir, "desktop");
        string electronExe = Path.Combine(desktopDir, "node_modules", "electron", "dist", "electron.exe");
        string mainJs = Path.Combine(desktopDir, "main.js");
        string uiIndex = Path.Combine(rootDir, "ui", "dist", "index.html");
        string frozenEngineExe = Path.Combine(rootDir, "engine", "nexo-engine", "nexo-engine.exe");
        string pythonExe = Path.Combine(rootDir, "engine", ".venv", "Scripts", "python.exe");

        string[] required = { electronExe, mainJs, uiIndex };
        foreach (string path in required)
        {
            if (!File.Exists(path))
            {
                MessageBox.Show(
                    "Arquivo obrigatório não encontrado:\n" + path + "\n\nExecute scripts\\setup.ps1 antes de iniciar o Nexo Torrent.",
                    "Nexo Torrent",
                    MessageBoxButtons.OK,
                    MessageBoxIcon.Error
                );
                return 1;
            }
        }

        if (!File.Exists(frozenEngineExe) && !File.Exists(pythonExe))
        {
            MessageBox.Show(
                "Motor do Nexo Torrent não encontrado em:\n" + frozenEngineExe + "\nnem em:\n" + pythonExe + "\n\nExecute scripts\\setup.ps1 antes de iniciar.",
                "Nexo Torrent",
                MessageBoxButtons.OK,
                MessageBoxIcon.Error
            );
            return 1;
        }

        var argBuilder = new StringBuilder();
        argBuilder.Append(QuoteArg(desktopDir));
        if (args != null)
        {
            foreach (string arg in args)
            {
                if (!string.IsNullOrWhiteSpace(arg))
                {
                    argBuilder.Append(' ').Append(QuoteArg(arg));
                }
            }
        }

        try
        {
            var psi = new ProcessStartInfo
            {
                FileName = electronExe,
                Arguments = argBuilder.ToString(),
                WorkingDirectory = desktopDir,
                UseShellExecute = false,
                WindowStyle = ProcessWindowStyle.Normal
            };
            Process.Start(psi);
            return 0;
        }
        catch (Exception ex)
        {
            MessageBox.Show(
                "Falha ao iniciar Nexo Torrent:\n" + ex.Message,
                "Nexo Torrent",
                MessageBoxButtons.OK,
                MessageBoxIcon.Error
            );
            return 1;
        }
    }
}

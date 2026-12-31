#Requires -Version 5.1
# Optional Windows measurements on a host without Python.
# Run from the checkout with -Candidate .\hellfire.exe -Output .\windows.json.
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Candidate,
    [Parameter(Mandatory = $true)][string]$Output,
    [string]$Source,
    [string]$Fixtures,
    [string]$Controls,
    [ValidateSet(0, 1, 3, 5, 7, 9)][int]$FunctionRounds = 0,
    [ValidateRange(1, 10000)][int]$Builds = 11,
    [ValidateRange(1, 10000)][int]$Runs = 41,
    [ValidateRange(1, 10000)][int]$Rebuilds = 3
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (!$Source) { $Source = Split-Path -Parent $PSScriptRoot }
if (!$Fixtures) { $Fixtures = $Source }
if ($env:OS -ne 'Windows_NT' -or -not [Environment]::Is64BitProcess) {
    throw 'Use 64-bit PowerShell on Windows.'
}

# Keep the child handle open. The peak working set survives process exit,
# including short commands whose lifetime is shorter than a sampling interval.
if (-not ('HellfireBenchmarkProcess' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
public static class HellfireBenchmarkProcess {
    [StructLayout(LayoutKind.Sequential, Size = 72)]
    struct Counters { public uint Size, Faults; public ulong Peak; }

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool K32GetProcessMemoryInfo(IntPtr process, ref Counters counters, uint size);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool GetProcessTimes(IntPtr process, out long started, out long stopped,
                                       out long system, out long user);

    public static ulong PeakBytes(IntPtr process) {
        var counters = new Counters { Size = 72 };
        if (!K32GetProcessMemoryInfo(process, ref counters, 72))
            throw new Win32Exception(Marshal.GetLastWin32Error());
        return counters.Peak;
    }

    public static long CpuNanoseconds(IntPtr process) {
        long start, stop, system, user;
        if (!GetProcessTimes(process, out start, out stop, out system, out user))
            throw new Win32Exception(Marshal.GetLastWin32Error());
        return (system + user) * 100;
    }
}
'@
}

function Get-HellfireArtifact([string]$Path) {
    return @{
        bytes = (Get-Item -LiteralPath $Path).Length
        sha256 = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
    }
}

function Invoke-HellfireTrial([string]$Program, [string[]]$Arguments, [string]$Directory) {
    # Our inputs are numbers, words and file paths, with no embedded quotes.
    if ($Arguments -match '"') { throw 'Unexpected quote in trial argument.' }
    $process = [Diagnostics.Process]::new()
    $start = $process.StartInfo
    $start.FileName = $Program
    $start.WorkingDirectory = $Directory
    $start.Arguments = '"' + ($Arguments -join '" "') + '"'
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.StandardOutputEncoding = [Text.Encoding]::UTF8
    $start.StandardErrorEncoding = [Text.Encoding]::UTF8
    $start.EnvironmentVariables['PATH'] = $isolated
    try {
        $timer = [Diagnostics.Stopwatch]::StartNew()
        if (-not $process.Start()) { throw "Cannot launch $Program" }
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        $process.WaitForExit()
        $timer.Stop()
        if ($process.ExitCode -ne 0) {
            throw "$Program $Arguments exited $($process.ExitCode) $($stderr.Result) $($stdout.Result)"
        }
        $peak = [HellfireBenchmarkProcess]::PeakBytes($process.Handle)
        if ($peak -eq 0) { throw "Missing peak working set for $Program" }
        return @{
            wall_ns = [long]($timer.ElapsedTicks * 1e9 / [Diagnostics.Stopwatch]::Frequency)
            cpu_ns = [HellfireBenchmarkProcess]::CpuNanoseconds($process.Handle)
            peak_bytes = $peak
            stdout = $stdout.Result.Trim()
        }
    } finally {
        $process.Dispose()
    }
}

function Save-HellfireSamples($Name, $Tag, $first, $samples) {
    $Count = $samples.Count
    $summary = @{first = $first; samples = $samples.ToArray()}
    foreach ($metric in 'wall_ns', 'cpu_ns', 'peak_bytes') {
        $ordered = @($samples | ForEach-Object { $_[$metric] } | Sort-Object)
        foreach ($q in 50, 95, 99) {
            if ($q -eq 50 -or $Count -ge (100 / (100 - $q))) {
                $summary[$metric + '_p' + $q] = $ordered[[math]::Ceiling($q * $Count / 100) - 1]
            }
        }
        $summary[$metric + '_max'] = $ordered[-1]
    }
    $report.metrics[$Name][$Tag] = $summary
    Write-Host ('{0} {1:F3} ms  {2} B' -f "$Name $Tag", ($summary.wall_ns_p50 / 1e6), $summary.peak_bytes_p50)
}

function Measure-HellfireSeries {
    param([string]$Name, [int]$Count, [string]$Program, [string[]]$Arguments,
          [string]$Directory, [string]$Product, [string]$Expected, [string]$Control)
    $samples = [Collections.Generic.List[object]]::new()
    $otherSamples = [Collections.Generic.List[object]]::new()
    $artifact = $null
    for ($i = 0; $i -le $Count; $i++) {
        if ($Product) {
            for ($attempt = 0; [IO.File]::Exists($Product); $attempt++) {
                try { [IO.File]::Delete($Product) }
                catch {
                    if ($attempt -ge 7) { throw }
                    Start-Sleep -Milliseconds (10 -shl $attempt)
                }
            }
        }
        if ($Control -and $i % 2 -eq 1) { $other = Invoke-HellfireTrial $Control $Arguments $Directory }
        $trial = Invoke-HellfireTrial $Program $Arguments $Directory
        if ($Control) {
            if ($i % 2 -eq 0) { $other = Invoke-HellfireTrial $Control $Arguments $Directory }
            if ($other.stdout -cne $Expected) { throw "$Name control returned $($other.stdout)." }
            $other.Remove('stdout')
            if ($i -eq 0) { $otherFirst = $other } else { $otherSamples.Add($other) }
        }
        if ($Product) {
            $file = Get-HellfireArtifact $Product
            if ($artifact -and $file.sha256 -ne $artifact.sha256) { throw "$Name changed bytes." }
            $artifact = $file
        } elseif ($Expected) {
            if ($trial.stdout -cne $Expected) { throw "$Name expected $Expected, got $($trial.stdout)" }
        } else {
            $data = ConvertFrom-Json -InputObject $trial.stdout
            if ($data.status -cne 'PASS') { throw "$Name failed." }
            switch ($Name) {
                'check' { if ($data.types.main -cne 'Int') { throw 'Incorrect result type.' } }
                'docs' { if ($data.outline.title -cnotcontains 'search') { throw 'Missing search.' } }
                'simulate' { if ($data.committed.values.charge -ne 70) { throw 'Incorrect charge.' } }
                default { throw "Missing validator for $Name" }
            }
        }
        $trial.Remove('stdout')
        if ($i -eq 0) { $first = $trial } else { $samples.Add($trial) }
    }
    $report.metrics[$Name] = @{}
    Save-HellfireSamples $Name candidate $first $samples
    if ($Control) { Save-HellfireSamples $Name control $otherFirst $otherSamples }
    return $artifact
}

function Measure-HellfireEffects {
    $files = [IO.Directory]::GetFiles((Join-Path $Source 'compiler'), '*.hellfire')
    [Array]::Sort($files, [StringComparer]::Ordinal)
    $files += Join-Path $PSScriptRoot 'independence_bench.hellfire'
    $parts = foreach ($file in $files) { [IO.File]::ReadAllText($file) }
    $sourceFile = Join-Path $work 'validation.hellfire'
    $driver = Join-Path $work 'validation.exe'
    $graph = Join-Path $work 'graph.hellfire'
    $utf8 = [Text.UTF8Encoding]::new($false)
    [IO.File]::WriteAllText($sourceFile, ($parts -join "`n"), $utf8)
    $null = Invoke-HellfireTrial $cli @('build',$sourceFile,'--entry','bench_validation','-o',$driver) $isolated
    $repetitions = 256
    $report.effects = @{driver = Get-HellfireArtifact $sourceFile; repetitions = $repetitions}
    $tags = 'types','validate','infer'
    foreach ($label in 'inferred','declared') {
        $flag = ($label -eq 'declared').ToString().ToLowerInvariant()
        $text = (Invoke-HellfireTrial $driver @($flag,'0','0') $work).stdout
        [IO.File]::WriteAllText($graph, $text + "`n", $utf8)
        $name = $label + '.validation'
        $report.metrics[$name] = @{}
        $first = @{}
        $samples = @{}
        foreach ($tag in $tags) { $samples[$tag] = [Collections.Generic.List[object]]::new() }
        for ($i = 0; $i -le $Builds; $i++) {
            $order = if ($i % 2) { 2,1,0 } else { 0,1,2 }
            foreach ($mode in $order) {
                $tag = $tags[$mode]
                $trial = Invoke-HellfireTrial $driver @($flag,$repetitions,$mode) $work
                $expected = if ($mode -eq 2) { 2 * $repetitions } else { $repetitions }
                if ($trial.stdout -cne [string]$expected) { throw "Incorrect $name result for $tag" }
                $trial.Remove('stdout')
                if ($i -eq 0) { $first[$tag] = $trial } else { $samples[$tag].Add($trial) }
            }
        }
        foreach ($tag in $tags) { Save-HellfireSamples $name $tag $first[$tag] $samples[$tag] }
        $build = @('build',$graph,'--entry','f255','-o',$app)
        $binary = Measure-HellfireSeries ($label + '.build') $Builds $cli $build $isolated -Product $app
        $report.applications[$label] = @{
            source = Get-HellfireArtifact $graph
            entry = 'f255'; args = @('42'); expected = 42; std = $false
            executables = @{candidate = $binary}
        }
        Measure-HellfireSeries ($label + '.run') $Runs $app @('42') $work -Expected '42'
    }
    $report.effects.identical_executables = $report.applications.declared.executables.candidate.sha256 -eq $report.applications.inferred.executables.candidate.sha256
}

function Measure-HellfireProviders {
    $sourceFile = Join-Path $Source 'examples/providers.hellfire'
    $fakes = Join-Path $Source 'examples/provider_fakes.hellfire'
    $direct = Join-Path $work 'direct.hellfire'
    $text = [IO.File]::ReadAllText($sourceFile)
    $start = $text.IndexOf("`nfn ", [StringComparison]::Ordinal)
    $body = $text.Substring($start)
    $flags = @()
    foreach ($pair in 'os_now=fixed_clock','os_read=stored','os_save=decline') {
        $service, $provider = $pair.Split('=')
        $body = $body.Replace($service + '(', $provider + '(')
        $flags += '--provide', $pair
    }
    if ($body.Contains('os_')) { throw 'Unbound host call in the direct provider control' }
    [IO.File]::WriteAllText($direct, $text.Substring(0, $start) + $body, [Text.UTF8Encoding]::new($false))
    $report.providers = @{
        source = Get-HellfireArtifact $sourceFile
        direct = Get-HellfireArtifact $direct
        fakes = Get-HellfireArtifact $fakes
    }
    $name = 'providers.run'
    $report.metrics[$name] = @{}
    $first = @{}
    $samples = @{}
    $calls = @{direct = @($direct); bound = $flags + $sourceFile}
    foreach ($tag in $calls.Keys) { $samples[$tag] = [Collections.Generic.List[object]]::new() }
    for ($i = 0; $i -le $Runs; $i++) {
        $order = if ($i % 2) { 'bound','direct' } else { 'direct','bound' }
        foreach ($tag in $order) {
            $params = @('run','--json','--with',$fakes) + $calls[$tag] + 'notes'
            $trial = Invoke-HellfireTrial $cli $params $isolated
            $data = ConvertFrom-Json -InputObject $trial.stdout
            if ($data.status -cne 'PASS' -or $data.result -cne 'kept original') { throw "Incorrect $tag provider outcome" }
            $trial.Remove('stdout')
            if ($i -eq 0) { $first[$tag] = $trial } else { $samples[$tag].Add($trial) }
        }
    }
    foreach ($tag in $calls.Keys) { Save-HellfireSamples $name $tag $first[$tag] $samples[$tag] }
}

$Source = (Resolve-Path -LiteralPath $Source).ProviderPath
$Fixtures = (Resolve-Path -LiteralPath $Fixtures).ProviderPath
$Candidate = (Resolve-Path -LiteralPath $Candidate).ProviderPath
$Output = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Output)
$manifest = Join-Path $PSScriptRoot 'independence_bench.json'
$cases = Get-Content -LiteralPath $manifest -Encoding UTF8 -Raw | ConvertFrom-Json
$work = Join-Path ([IO.Path]::GetTempPath()) ('hellfire-bench-' + [guid]::NewGuid())
$isolated = Join-Path $work 'native'
$cli = Join-Path $isolated 'hellfire.exe'
$app = Join-Path $work 'application.exe'
$report = @{
    os = 'Windows'; release = [Environment]::OSVersion.VersionString
    machine = $env:PROCESSOR_ARCHITECTURE
    harness = Get-HellfireArtifact $PSCommandPath
    cases = Get-HellfireArtifact $manifest
    method = 'New process per trial. First excluded from nearest-rank percentiles. Wall and CPU include startup. Memory is process peak working set in bytes.'
    tools = @{}; applications = @{}; metrics = @{}; status = 'FAIL'
}
$stream = [IO.File]::Open($Output, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write)
try {
    [void][IO.Directory]::CreateDirectory($isolated)
    [IO.File]::Copy($Candidate, $cli)
    $tool = Get-HellfireArtifact $cli
    $tool.installed_bytes = $tool.bytes
    $tool.package = @{bytes = $tool.bytes; files = 1; unpacked_bytes = $tool.bytes}
    $tool.version = (Invoke-HellfireTrial $cli @('--version') $isolated).stdout
    $report.tools.candidate = $tool
    $report.std = Get-HellfireArtifact (Join-Path $Fixtures 'std/core.hellfire')
    if ($Controls) {
        $Controls = (Resolve-Path -LiteralPath $Controls).ProviderPath
        $report.control = Get-Content -LiteralPath (Join-Path $Controls 'reference.json') -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($report.control.std.sha256 -ne $report.std.sha256 -or $report.control.cases.sha256 -ne $report.cases.sha256) {
            throw 'Reference inputs or standard library changed.'
        }
    }
    foreach ($case in $cases) {
        $file = Join-Path $Fixtures $case.source
        $build = @('build')
        if ($case.std) { $build += '--std' }
        $build += @($file, '--entry', $case.entry, '-o', $app)
        $binary = Measure-HellfireSeries ($case.name + '.build') $Builds $cli $build $isolated -Product $app
        $report.applications[$case.name] = @{
            source = Get-HellfireArtifact $file
            entry = $case.entry; args = $case.args; expected = $case.expected
            std = $case.std; executables = @{candidate = $binary}
        }
        $reference = ''
        if ($Controls) {
            $reference = Join-Path $Controls ($case.name + '.exe')
            $info = Get-HellfireArtifact $reference
            $unit = $report.control.units.($case.name)
            if ($unit.image.sha256 -ne $info.sha256 -or $unit.source.sha256 -ne $report.applications[$case.name].source.sha256) {
                throw "Reference executable or source changed for $($case.name)."
            }
            $report.applications[$case.name].executables.control = $info
        }
        Measure-HellfireSeries ($case.name + '.run') $Runs $app $case.args $work -Expected $case.expected -Control $reference
        if ($case.small) {
            $small = Invoke-HellfireTrial $app @($case.small[0]) $work
            if ($small.stdout -cne [string]$case.small[1]) { throw "Incorrect small input for $($case.name)" }
            if ($Controls -and (Invoke-HellfireTrial $reference @($case.small[0]) $work).stdout -cne $small.stdout) {
                throw "Incorrect small control for $($case.name)"
            }
            if ($FunctionRounds) {
                $calls = Join-Path $work 'call.json'
                [IO.File]::WriteAllText($calls, "[[$($case.small[0])]]")
                $flags = @('optimize', $file, '--entry', $case.entry, '--workloads', $calls,
                           '--arg', 'n=0..7', '--rounds', $FunctionRounds, '--json')
                if ($case.std) { $flags += '--std' }
                $trial = (Invoke-HellfireTrial $cli $flags $isolated).stdout | ConvertFrom-Json
                $native = $trial.workloads[0].candidates[0]
                if (!$trial.complete -or $trial.regressions_observed -or $native.samples -ne 1000 -or
                    $native.executable_id -ne "sha256:$($binary.sha256)") {
                    throw "Measurement disagrees with standalone $($case.name)"
                }
                $report.applications[$case.name].function_trials = @{candidate = $trial}
            }
        }
    }
    $search = Join-Path $Fixtures 'examples/search.hellfire'
    $battery = Join-Path $Fixtures 'examples/battery.hellfire'
    foreach ($action in 'check', 'docs') {
        Measure-HellfireSeries $action $Runs $cli @($action, $search, '--json') $isolated
    }
    $simulation = @('simulate', $battery, '--scenario', 'two_draws', '--inputs', '10,20', '--json')
    Measure-HellfireSeries 'simulate' $Runs $cli $simulation $isolated
    Measure-HellfireEffects
    Measure-HellfireProviders
    $first = Join-Path $work 'stage1.exe'
    $second = Join-Path $work 'stage2.exe'
    $report.stage1 = Measure-HellfireSeries 'rebuild' $Rebuilds $cli @('rebuild', '-o', $first) $Source -Product $first
    $null = Invoke-HellfireTrial $first @('rebuild', '-o', $second) $Source
    $report.stage2 = Get-HellfireArtifact $second
    if ($report.stage1.sha256 -ne $report.stage2.sha256) { throw 'Local compiler generations differ.' }
    $report.candidate_matches_rebuild = $tool.sha256 -eq $report.stage1.sha256
    $again = Join-Path $work 'rebuilt.exe'
    $sourceFile = Join-Path $Fixtures 'examples/add.hellfire'
    $null = Invoke-HellfireTrial $second @('build', $sourceFile, '--entry', 'add', '-o', $again) $work
    if ((Invoke-HellfireTrial $again @('19', '23') $work).stdout -cne '42' -or
        (Get-HellfireArtifact $again).sha256 -ne $report.applications.add.executables.candidate.sha256) {
        throw 'Rebuilt compiler produced a different add application.'
    }
    $report.status = 'PASS'
} catch {
    $report.error = $_.Exception.Message
    throw
} finally {
    try {
        $json = ConvertTo-Json -InputObject $report -Depth 16
        $bytes = [Text.Encoding]::UTF8.GetBytes($json)
        $stream.Write($bytes, 0, $bytes.Length)
    } finally {
        $stream.Dispose()
        for ($i = 0; [IO.Directory]::Exists($work); $i++) {
            try { [IO.Directory]::Delete($work, $true) }
            catch {
                if ($i -ge 7) { throw }
                Start-Sleep -Milliseconds (10 -shl $i)
            }
        }
    }
}

#Requires -Version 5.1
# Optional Windows measurements on a host without Python.
# Run from the checkout with -Candidate .\hellfire.exe -Output .\windows.json.
# This script measures host builds only. Use independence_gate.py on another
# machine to analyze multiple reports from this same Windows installation.
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Candidate,
    [Parameter(Mandatory = $true)][string]$Output,
    [string]$Source,
    [string]$Fixtures,
    [string]$Controls,
    [switch]$ControlCalls,
    [switch]$Breakdown,
    [string]$Checkpoint,
    [string]$CheckpointSource,
    [string]$CheckpointManifest,
    [ValidateSet('unspecified', 'physical', 'virtualized', 'translated', 'emulated')][string]$Execution = 'unspecified',
    [ValidateSet('unspecified', 'idle', 'moderate', 'heavy')][string]$Load = 'unspecified',
    [ValidateRange(1, 10000)][int]$FunctionTrials = 1,
    [ValidateSet(0, 1, 3, 5, 7, 9)][int]$FunctionRounds = 0,
    [ValidateRange(1, 10000)][int]$Builds = 11,
    [ValidateRange(1, 10000)][int]$Emits = $Builds,
    [ValidateRange(1, 10000)][int]$Runs = 41,
    [ValidateRange(1, 10000)][int]$Rebuilds = 3
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$windowsEmit = @{
    checkpoint = '0688ab6097b02b9728cb0111e2da7cfed5083de0775f77f7564f74f75bd796a0'
    candidate = '62b60335d1dbaf63e58f4ac68b4d286aa4c9523e2c3e616198b3e1b234f492b8'
}
if (!$Source) { $Source = Split-Path -Parent $PSScriptRoot }
if (!$Fixtures) { $Fixtures = $Source }
if ([bool]$Checkpoint -ne [bool]$CheckpointSource -or ($CheckpointManifest -and !$Checkpoint)) {
    throw 'Provide -Checkpoint and -CheckpointSource together.'
}
if ($ControlCalls -and !$Controls) { throw '-ControlCalls requires -Controls.' }
if ($PSBoundParameters.ContainsKey('Emits') -and !$Breakdown) { throw '-Emits requires -Breakdown.' }
if ($FunctionTrials -gt 1 -and !$FunctionRounds) { throw '-FunctionTrials requires -FunctionRounds.' }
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

    public static long[] CpuNanoseconds(IntPtr process) {
        long start, stop, system, user;
        if (!GetProcessTimes(process, out start, out stop, out system, out user))
            throw new Win32Exception(Marshal.GetLastWin32Error());
        return new long[] { user * 100, system * 100 };
    }

    // Same size-prefixed LZ4 blocks as tests/x64_assembly.py. Validate the
    // uncompressed runtime actually linked into the comparison executable.
    static int Length(byte[] bytes, ref int i, int stop, int n) {
        if (n == 15) {
            int more;
            do {
                if (i == stop) throw new FormatException("Truncated LZ4 length");
                more = bytes[i++];
                n = checked(n + more);
            } while (more == 255);
        }
        return n;
    }

    public static byte[] Unpack(byte[] bytes, int i, int count, int size) {
        int stop = checked(i + count);
        if (count < 4 || stop > bytes.Length || BitConverter.ToInt32(bytes, i) != size)
            throw new FormatException("Packed runtime size differs from the reference");
        i += 4;
        var decoded = new byte[size];
        int j = 0;
        while (i < stop) {
            int token = bytes[i++];
            int n = Length(bytes, ref i, stop, token >> 4);
            if (n > stop - i || n > size - j) break;
            Buffer.BlockCopy(bytes, i, decoded, j, n);
            i += n;
            j += n;
            if (i == stop && j == size) return decoded;
            if (stop - i < 2) break;
            int distance = BitConverter.ToUInt16(bytes, i);
            i += 2;
            n = checked(4 + Length(bytes, ref i, stop, token & 15));
            if (distance == 0 || distance > j || n > size - j) break;
            for (; n > 0; --n, ++j) decoded[j] = decoded[j - distance];
        }
        throw new FormatException("Invalid compressed runtime");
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

function Get-HellfireHash([byte[]]$Bytes, [int]$Offset = 0, [int]$Length = $Bytes.Length) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        return [BitConverter]::ToString($sha.ComputeHash($Bytes, $Offset, $Length)).Replace('-', '').ToLowerInvariant()
    } finally { $sha.Dispose() }
}

function Get-HellfireSources([string]$Root) {
    $names = @('tools/compiler.sources', 'std/core.hellfire')
    $names += [IO.File]::ReadAllLines((Join-Path $Root 'tools/compiler.sources'))
    $runtime = [IO.Directory]::GetFiles((Join-Path $Root 'runtime'), '*', [IO.SearchOption]::AllDirectories)
    [Array]::Sort($runtime, [StringComparer]::Ordinal)
    foreach ($file in $runtime) { $names += $file.Substring($Root.Length + 1).Replace('\', '/') }
    $size = 0
    $lines = foreach ($name in $names) {
        $bytes = [IO.File]::ReadAllBytes((Join-Path $Root $name))
        $size += $bytes.Length
        (Get-HellfireHash $bytes) + '  ' + $name
    }
    return @{
        sha256 = Get-HellfireHash ([Text.Encoding]::UTF8.GetBytes(($lines -join [char]10) + [char]10))
        bytes = $size; files = $names.Length
    }
}

function Get-HellfireRuntimeHash([string]$Program, [int]$ExpectedBytes) {
    # The direct C caller includes the runtime object carried by Hellfire.
    $bytes = [IO.File]::ReadAllBytes($Program)
    $text = [Text.Encoding]::ASCII.GetString($bytes)
    $start = $text.IndexOf('GS7' + [char]1, [StringComparison]::Ordinal)
    if ($start -lt 8) { throw 'Missing runtime bundle.' }
    $end = $start + [BitConverter]::ToInt64($bytes, $start - 8)
    if ($end -gt $bytes.Length) { throw 'Invalid runtime bundle length.' }
    for ($i = $start + 4; $i -lt $end;) {
        if ($end - $i -lt 5) { throw 'Truncated runtime entry.' }
        $length = $bytes[$i]
        $size = [BitConverter]::ToUInt32($bytes, $i + 1)
        if ($end - $i - 5 - $length -lt $size) { throw 'Invalid runtime entry size.' }
        $name = $text.Substring($i + 5, $length)
        $i += 5 + $length
        if ($name -ceq 'windows-x64-x64.o') { return Get-HellfireHash $bytes $i $size }
        if ($name -ceq 'windows-x64-x64.o.lz4') {
            return Get-HellfireHash ([HellfireBenchmarkProcess]::Unpack($bytes, $i, $size, $ExpectedBytes))
        }
        $i += $size
    }
    throw 'Missing Windows x64 runtime.'
}

function Invoke-HellfireTrial([string]$Program, [string[]]$Arguments, [string]$Directory, [byte[]]$Feed) {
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
    $start.RedirectStandardInput = $null -ne $Feed
    $start.StandardOutputEncoding = [Text.Encoding]::UTF8
    $start.StandardErrorEncoding = [Text.Encoding]::UTF8
    $start.EnvironmentVariables['PATH'] = $isolated
    # Preserve the frozen worker and CLI listing bytes, including any BOM
    # or line ending changes that text decoding and trimming could hide.
    $buffer = $null
    if ($null -ne $Feed -or $Arguments[0] -eq 'emit') { $buffer = [IO.MemoryStream]::new() }
    try {
        $timer = [Diagnostics.Stopwatch]::StartNew()
        if (-not $process.Start()) { throw "Cannot launch $Program" }
        if ($null -ne $buffer) { $stdout = $process.StandardOutput.BaseStream.CopyToAsync($buffer) }
        else { $stdout = $process.StandardOutput.ReadToEndAsync() }
        $stderr = $process.StandardError.ReadToEndAsync()
        if ($null -ne $Feed) {
            $process.StandardInput.BaseStream.Write($Feed, 0, $Feed.Length)
            $process.StandardInput.BaseStream.Close()
        }
        $process.WaitForExit()
        $timer.Stop()
        if ($null -ne $buffer) {
            $stdout.Wait()
            $data = $buffer.ToArray()
        } else { $data = $stdout.Result.Trim() }
        if ($process.ExitCode -ne 0) {
            if ($null -ne $buffer) { $data = [Text.Encoding]::UTF8.GetString($data) }
            throw "$Program $Arguments exited $($process.ExitCode) $($stderr.Result) $data"
        }
        $peak = [HellfireBenchmarkProcess]::PeakBytes($process.Handle)
        if ($peak -eq 0) { throw "Missing peak working set for $Program" }
        $cpu = [HellfireBenchmarkProcess]::CpuNanoseconds($process.Handle)
        return @{
            wall_ns = [long]($timer.ElapsedTicks * 1e9 / [Diagnostics.Stopwatch]::Frequency)
            user_ns = $cpu[0]; system_ns = $cpu[1]; cpu_ns = $cpu[0] + $cpu[1]
            peak_bytes = $peak
            stdout = $data
        }
    } finally {
        if ($null -ne $buffer) { $buffer.Dispose() }
        $process.Dispose()
    }
}

function Save-HellfireSamples($Name, $Tag, $first, $samples) {
    $Count = $samples.Count
    $summary = @{first = $first; samples = $samples.ToArray()}
    $elapsed = 0L
    foreach ($row in $samples) { $elapsed += $row.wall_ns }
    $summary.throughput_per_s = [math]::Round(1e9 * $Count / $elapsed, 6)
    foreach ($metric in 'wall_ns', 'user_ns', 'system_ns', 'cpu_ns', 'peak_bytes') {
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

function Get-HellfireOrder([string[]]$Names, [int]$Round) {
    $index = [math]::Max(0, $Round - 1)
    $shift = if ($Names.Length -gt 2) { [math]::Floor($index / 2) } else { 0 }
    for ($i = 0; $i -lt $Names.Length; $i++) {
        $j = if ($index % 2) { $Names.Length - 1 - $i } else { $i }
        $Names[($j + $shift) % $Names.Length]
    }
}

function Measure-HellfireSeries {
    param([string]$Name, [int]$Count, [Collections.IDictionary]$Programs, [string[]]$Arguments,
          [Collections.IDictionary]$Products, [string]$Expected, [byte[]]$Feed)
    $first = @{}
    $samples = @{}
    $artifacts = @{}
    foreach ($tag in $Programs.Keys) { $samples[$tag] = [Collections.Generic.List[object]]::new() }
    for ($i = 0; $i -le $Count; $i++) {
        $pos = 0
        foreach ($tag in (Get-HellfireOrder @($Programs.Keys) $i)) {
            $params = $Arguments
            if ($Products) {
                $file = $Products[$tag]
                # Windows can retain an executable after exit. This is outside the
                # timer and does not retry the actual build or timed program.
                for ($attempt = 0; [IO.File]::Exists($file); $attempt++) {
                    try { [IO.File]::Delete($file) }
                    catch {
                        if ($attempt -ge 7) { throw }
                        Start-Sleep -Milliseconds (10 -shl $attempt)
                    }
                }
                if ($Name -eq 'rebuild') { $params += '--root', $roots[$tag] }
                if ($Name -eq 'rebuild.shared') { $params += '--root', $roots.checkpoint }
                $params += '-o', $file
            }
            $trial = Invoke-HellfireTrial $Programs[$tag] $params $isolated $Feed
            if ($Products) {
                $image = Get-HellfireArtifact $file
            } elseif ($Name -eq 'compiler06.emit') {
                $image = @{bytes = $trial.stdout.Length; sha256 = Get-HellfireHash $trial.stdout}
                if ($image.sha256 -cne $windowsEmit[$tag]) {
                    throw "$tag compiler06.emit expected $($windowsEmit[$tag]), got $($image.sha256)"
                }
            }
            if ($Products -or $Name -eq 'compiler06.emit') {
                if ($artifacts.ContainsKey($tag) -and $artifacts[$tag].sha256 -ne $image.sha256) {
                    throw "$Name changed bytes for $tag."
                }
                $artifacts[$tag] = $image
            } elseif ($Name -eq 'compiler06.run') {
                if ((Get-HellfireHash $trial.stdout) -cne $Expected) {
                    throw "Frozen $tag compiler emitted unexpected assembly."
                }
            } elseif ($Expected) {
                if ($trial.stdout -cne $Expected) { throw "$Name $tag expected $Expected, got $($trial.stdout)" }
            } else {
                $data = ConvertFrom-Json -InputObject $trial.stdout
                if ($data.status -cne 'PASS') { throw "$Name failed for $tag." }
                switch ($Name) {
                    'check' { if ($data.types.main -cne 'Int') { throw 'Incorrect result type.' } }
                    'docs' { if ($data.outline.title -cnotcontains 'search') { throw 'Missing search.' } }
                    'simulate' { if ($data.committed.values.charge -ne 70) { throw 'Incorrect charge.' } }
                    'battery.run' {
                        if ($data.committed.values.charge -ne 70) { throw 'Incorrect model result.' }
                        if ($i -eq 0 -and $pos -eq 0) { $modelOutput = $trial.stdout }
                        if ($trial.stdout -cne $modelOutput) { throw 'Model outputs differ.' }
                    }
                    default { throw "Missing validator for $Name" }
                }
            }
            $trial.Remove('stdout')
            $trial.round = $i
            $trial.position = $pos
            $pos++
            if ($i -eq 0) { $first[$tag] = $trial } else { $samples[$tag].Add($trial) }
        }
    }
    $report.metrics[$Name] = @{}
    foreach ($tag in $Programs.Keys) { Save-HellfireSamples $Name $tag $first[$tag] $samples[$tag] }
    if ($Products -or $Name -eq 'compiler06.emit') { return $artifacts }
}

function Measure-HellfireBreakdown {
    $file = Join-Path $Fixtures 'examples/battery.hellfire'
    $images = Measure-HellfireSeries 'battery.build' $Builds $compilers @('build', $file, '--profile', 'simulate') -Products $apps
    $params = @('run', '--inputs', '10,20', '--json')
    $report.applications.battery = @{source = Get-HellfireArtifact $file; args = $params; executables = $images}
    Measure-HellfireSeries 'battery.run' $Runs $apps $params

    $files = [IO.Directory]::GetFiles((Join-Path $Fixtures 'compiler'), '*.hellfire')
    [Array]::Sort($files, [StringComparer]::Ordinal)
    $parts = foreach ($part in $files) { [IO.File]::ReadAllText($part) }
    $bytes = [Text.Encoding]::UTF8.GetBytes(($parts -join ''))
    if ((Get-HellfireHash $bytes) -ne 'd6c42e1c0d41c6b37ee9a0bbd1974afd12c018707b9258307909110a156f7819') {
        $report.skipped = @('compiler06 requires 1358cd2 compiler sources')
        return
    }
    $file = Join-Path $work 'compiler.hellfire'
    [IO.File]::WriteAllBytes($file, $bytes)
    $build = @('build', $file, '--entry', 'main')
    $expected = '308c29f3288061d7f94d6efe045cceea5114325242c124d239536a0ed817d569'
    $images = Measure-HellfireSeries 'compiler06.build' $Builds $compilers $build -Products $apps
    $record = @{source = Get-HellfireArtifact $file; entry = 'main'; executables = $images; expected = $expected}
    $report.applications.compiler06 = $record
    Measure-HellfireSeries 'compiler06.run' $Runs $apps @('-', 'main') -Feed $bytes -Expected $expected
    $record.assembly = Measure-HellfireSeries 'compiler06.emit' $Emits $compilers @('emit', $file, '--entry', 'main')
    $paths = @{}
    foreach ($tag in $compilers.Keys) { $paths[$tag] = Join-Path $work "$tag.obj" }
    $record.objects = Measure-HellfireSeries 'compiler06.library' $Builds $compilers ($build + '--library') -Products $paths
}

function Measure-HellfireFunction($Case, $Record, [string[]]$Flags) {
    $calls = Join-Path $work 'call.json'
    [IO.File]::WriteAllText($calls, "[[$($Case.small[0])]]")
    $params = @('optimize') + $Flags + @('--workloads', $calls, '--arg', 'n=0..7', '--rounds', $FunctionRounds, '--json')
    $Record.function_trials = @{}
    $Record.function_samples = @{}
    foreach ($tag in $compilers.Keys) { $Record.function_samples[$tag] = [Collections.Generic.List[object]]::new() }
    for ($i = 1; $i -le $FunctionTrials; $i++) {
        $pos = 0
        foreach ($tag in (Get-HellfireOrder @($compilers.Keys) $i)) {
            $optimizer = Invoke-HellfireTrial $compilers[$tag] $params $isolated
            $trial = $optimizer.stdout | ConvertFrom-Json
            $optimizer.Remove('stdout')
            $measured = $trial.workloads[0]
            $native = $measured.candidates[0]
            if (!$trial.complete -or $trial.regressions_observed -or $native.samples -ne 1000 -or
                $native.name -cne 'native' -or $native.raw_ns.Length -ne 1000 -or
                $measured.inputs[0] -ne $Case.small[0] -or $measured.requested_rounds -ne $FunctionRounds -or
                $native.executable_id -ne "sha256:$($Record.executables[$tag].sha256)") {
                throw "Measurement disagrees with standalone $tag $($Case.name)"
            }
            if ($i -eq 1) { $Record.function_trials[$tag] = $trial }
            $native | Add-Member -NotePropertyName round -NotePropertyValue $i
            $native | Add-Member -NotePropertyName position -NotePropertyValue $pos
            $native | Add-Member -NotePropertyName optimizer -NotePropertyValue $optimizer
            $Record.function_samples[$tag].Add($native)
            $pos++
        }
    }
    foreach ($tag in $compilers.Keys) {
        $Record.function_samples[$tag] = $Record.function_samples[$tag].ToArray()
    }
}

function Measure-HellfireControlCalls($Case, $Record, [string[]]$Flags) {
    $name = $Case.name
    $caller = Join-Path $Controls ($name + '-calls.exe')
    $obj = Join-Path $work ($name + '.obj')
    $params = @('build', '--library') + $Flags + @('-o', $obj)
    $null = Invoke-HellfireTrial $cli $params $isolated
    if ((Get-HellfireArtifact $caller).sha256 -ne $report.control.units.$name.calls.sha256 -or
        (Get-HellfireArtifact $obj).sha256 -ne $report.control.calls.objects.'windows-x64'.$name.sha256) {
        throw "Rebuild independent caller with the current $name library."
    }
    $direct = (Invoke-HellfireTrial $caller $Case.small $work).stdout | ConvertFrom-Json
    if ($direct.frequency -le 0 -or $direct.batch -ne 128 -or
        $direct.control.Length -ne 101 -or $direct.candidate.Length -ne 101 -or
        ($direct.control + $direct.candidate | Measure-Object -Minimum).Minimum -le 0) {
        throw "Invalid independent caller samples for $name."
    }
    $Record.control_calls = $direct
}

function Test-HellfireRebuilt([string]$Compiler, [string]$OutputPath) {
    # Outside Measure-HellfireSeries, check the actual stage can link and run an ordinary app.
    $file = Join-Path $Fixtures 'examples/add.hellfire'
    $null = Invoke-HellfireTrial $Compiler @('build', $file, '--entry', 'add', '-o', $OutputPath) $work
    $result = (Invoke-HellfireTrial $OutputPath @('20', '22') $work).stdout
    if ($result -cne '42') { throw "$Compiler built add(20, 22) returning $result instead of 42." }
    return [int]$result
}

function Measure-HellfireRebuild([string]$Name) {
    $products = @{}
    foreach ($tag in $compilers.Keys) { $products[$tag] = Join-Path $work "$tag-$Name.exe" }
    $images = Measure-HellfireSeries $Name $Rebuilds $compilers @('rebuild') -Products $products
    $report.rebuilds[$Name] = $images
    foreach ($tag in $compilers.Keys) {
        $origin = if ($Name -eq 'rebuild.shared') { 'checkpoint' } else { $tag }
        $second = Join-Path $work "$tag-$Name-next.exe"
        $images[$tag].first_add = Test-HellfireRebuilt $products[$tag] (Join-Path $work "$tag-$Name-add.exe")
        $null = Invoke-HellfireTrial $products[$tag] @('rebuild', '--root', $roots[$origin], '-o', $second) $work
        $images[$tag].next_sha256 = (Get-HellfireArtifact $second).sha256
        if ($images[$tag].next_sha256 -ne $report.tools[$origin].sha256 -or
            ($Name -eq 'rebuild' -and $images[$tag].sha256 -ne $report.tools[$tag].sha256)) {
            throw "$Name did not reproduce $origin for $tag."
        }
        $images[$tag].next_add = Test-HellfireRebuilt $second (Join-Path $work "$tag-$Name-next-add.exe")
        if ($Name -eq 'rebuild' -and $tag -eq 'candidate') {
            $report.stage1 = Get-HellfireArtifact $products[$tag]
            $report.stage2 = Get-HellfireArtifact $second
            $report.candidate_matches_rebuild = $true
        }
    }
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
            $pos = 0
            foreach ($tag in (Get-HellfireOrder $tags $i)) {
                $mode = [Array]::IndexOf($tags, $tag)
                $trial = Invoke-HellfireTrial $driver @($flag,$repetitions,$mode) $work
                $expected = if ($mode -eq 2) { 2 * $repetitions } else { $repetitions }
                if ($trial.stdout -cne [string]$expected) { throw "Incorrect $name result for $tag" }
                $trial.Remove('stdout')
                $trial.round = $i
                $trial.position = $pos
                $pos++
                if ($i -eq 0) { $first[$tag] = $trial } else { $samples[$tag].Add($trial) }
            }
        }
        foreach ($tag in $tags) { Save-HellfireSamples $name $tag $first[$tag] $samples[$tag] }
        $build = @('build',$graph,'--entry','f255')
        $images = Measure-HellfireSeries ($label + '.build') $Builds $compilers $build -Products $apps
        $report.applications[$label] = @{
            source = Get-HellfireArtifact $graph
            entry = 'f255'; args = @('42'); expected = 42; std = $false
            executables = $images
        }
        Measure-HellfireSeries ($label + '.run') $Runs $apps @('42') -Expected '42'
    }
    foreach ($tag in $compilers.Keys) {
        if ($report.applications.declared.executables[$tag].sha256 -ne $report.applications.inferred.executables[$tag].sha256) {
            throw "Contracts changed the $tag executable."
        }
    }
    $report.effects.identical_executables = $true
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
        $pos = 0
        foreach ($tag in (Get-HellfireOrder @('direct','bound') $i)) {
            $params = @('run','--json','--with',$fakes) + $calls[$tag] + 'notes'
            $trial = Invoke-HellfireTrial $cli $params $isolated
            $data = ConvertFrom-Json -InputObject $trial.stdout
            if ($data.status -cne 'PASS' -or $data.result -cne 'kept original') { throw "Incorrect $tag provider outcome" }
            $trial.Remove('stdout')
            $trial.round = $i
            $trial.position = $pos
            $pos++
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
$roots = [ordered]@{candidate = $Source}
$compilers = [ordered]@{candidate = $cli}
$apps = [ordered]@{candidate = (Join-Path $work 'candidate.exe')}
if ($Checkpoint) {
    $Checkpoint = (Resolve-Path -LiteralPath $Checkpoint).ProviderPath
    $roots.checkpoint = (Resolve-Path -LiteralPath $CheckpointSource).ProviderPath
    $compilers.checkpoint = Join-Path $work 'other\hellfire.exe'
    $apps.checkpoint = Join-Path $work 'checkpoint.exe'
}
$report = @{
    os = 'Windows'; release = [Environment]::OSVersion.VersionString
    machine = $env:PROCESSOR_ARCHITECTURE
    run_id = [guid]::NewGuid().ToString('N')
    target = 'windows-x64'; execution = $Execution.ToLowerInvariant(); load = $Load.ToLowerInvariant(); cross = @{}
    timer_ns = [math]::Ceiling(1e9 / [Diagnostics.Stopwatch]::Frequency)
    plan = @{
        runs = $Runs; builds = $Builds; emits = $Emits; rebuilds = $Rebuilds
        function_rounds = $FunctionRounds; function_trials = $FunctionTrials
        checkout = $false; breakdown = [bool]$Breakdown; control_calls = [bool]$ControlCalls
    }
    harness = Get-HellfireArtifact $PSCommandPath
    cases = Get-HellfireArtifact $manifest
    method = 'New process per trial. First excluded from nearest-rank percentiles. Wall and CPU include startup. Throughput is commands per second of measured wall time. Optimizer data covers the entire command, separate from call timing. Offline and download count the raw executable. Development adds local rebuild inputs. OS and benchmark tools excluded.'
    accounting = 'Direct process CPU and peak working set. Excludes children of providers.run and optimize.'
    tools = @{}; applications = @{}; metrics = @{}; rebuilds = @{}; status = 'FAIL'
}
$stream = [IO.File]::Open($Output, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write)
try {
    [void][IO.Directory]::CreateDirectory($isolated)
    [IO.File]::Copy($Candidate, $cli)
    if ($Checkpoint) {
        [void][IO.Directory]::CreateDirectory((Join-Path $work 'other'))
        [IO.File]::Copy($Checkpoint, $compilers.checkpoint)
        if ($CheckpointManifest) {
            $report.checkpoint = Get-Content -LiteralPath $CheckpointManifest -Raw -Encoding UTF8 | ConvertFrom-Json
            if (!$report.checkpoint.revision -or
                (Get-HellfireArtifact $compilers.checkpoint).sha256 -ne $report.checkpoint.sha256.'windows-x64') {
                throw 'Checkpoint differs from the supplied manifest.'
            }
        }
    }
    $report.std = Get-HellfireArtifact (Join-Path $Fixtures 'std/core.hellfire')
    foreach ($tag in $compilers.Keys) {
        if ((Get-HellfireArtifact (Join-Path $roots[$tag] 'std/core.hellfire')).sha256 -ne $report.std.sha256) {
            throw "$tag uses a different standard library."
        }
        $tool = Get-HellfireArtifact $compilers[$tag]
        $tool.installed_bytes = $tool.bytes
        $tool.compiler_bytes = $tool.bytes
        $tool.package = @{bytes = $tool.bytes; files = 1; unpacked_bytes = $tool.bytes
                          sha256 = $tool.sha256; format = 'raw executable'}
        $sources = Get-HellfireSources $roots[$tag]
        $tool.offline = @{files = 1; unpacked_bytes = $tool.bytes}
        $tool.development = @{files = 1 + $sources.files; unpacked_bytes = $tool.bytes + $sources.bytes}
        $tool.source_sha256 = $sources.sha256
        $tool.version = (Invoke-HellfireTrial $compilers[$tag] @('--version') $isolated).stdout
        if (!$tool.version.EndsWith('windows-x64')) { throw "Expected a Windows x64 compiler for $tag." }
        $report.tools[$tag] = $tool
    }
    if ($Controls) {
        $Controls = (Resolve-Path -LiteralPath $Controls).ProviderPath
        $report.control = Get-Content -LiteralPath (Join-Path $Controls 'reference.json') -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($report.control.target -cne 'windows-x64' -or
            $report.control.std.sha256 -ne $report.std.sha256 -or $report.control.cases.sha256 -ne $report.cases.sha256) {
            throw 'Reference target, inputs or standard library changed.'
        }
        if ($ControlCalls) {
            $caller = Join-Path $PSScriptRoot 'reference_calls.c'
            $runtime = $report.control.calls.objects.'windows-x64'.runtime
            if ((Get-HellfireArtifact $caller).sha256 -ne $report.control.calls.caller.sha256 -or
                (Get-HellfireRuntimeHash $cli $runtime.bytes) -ne $runtime.sha256) {
                throw 'Rebuild independent callers with the current runtime and reference_calls.c.'
            }
        }
    }
    foreach ($case in $cases) {
        $file = Join-Path $Fixtures $case.source
        $flags = @()
        if ($case.std) { $flags += '--std' }
        $flags += @($file, '--entry', $case.entry)
        $build = @('build') + $flags
        $images = Measure-HellfireSeries ($case.name + '.build') $Builds $compilers $build -Products $apps
        $record = @{
            source = Get-HellfireArtifact $file
            entry = $case.entry; args = $case.args; expected = $case.expected
            std = $case.std; small = $case.small; executables = $images
        }
        $report.applications[$case.name] = $record
        $programs = [ordered]@{}
        foreach ($tag in $apps.Keys) { $programs[$tag] = $apps[$tag] }
        if ($Controls) {
            $programs.control = Join-Path $Controls ($case.name + '.exe')
            $info = Get-HellfireArtifact $programs.control
            $unit = $report.control.units.($case.name)
            if ($unit.image.sha256 -ne $info.sha256 -or $unit.source.sha256 -ne $record.source.sha256) {
                throw "Reference executable or source changed for $($case.name)."
            }
            $record.executables.control = $info
        }
        Measure-HellfireSeries ($case.name + '.run') $Runs $programs $case.args -Expected $case.expected
        if ($case.small) {
            foreach ($tag in $programs.Keys) {
                $small = Invoke-HellfireTrial $programs[$tag] @($case.small[0]) $work
                if ($small.stdout -cne [string]$case.small[1]) { throw "Incorrect small input for $tag $($case.name)" }
            }
            if ($FunctionRounds) { Measure-HellfireFunction $case $record $flags }
            if ($ControlCalls) { Measure-HellfireControlCalls $case $record $flags }
        }
    }
    $search = Join-Path $Fixtures 'examples/search.hellfire'
    $battery = Join-Path $Fixtures 'examples/battery.hellfire'
    foreach ($action in 'check', 'docs') {
        Measure-HellfireSeries $action $Runs $compilers @($action, $search, '--json')
    }
    $simulation = @('simulate', $battery, '--scenario', 'two_draws', '--inputs', '10,20', '--json')
    Measure-HellfireSeries 'simulate' $Runs $compilers $simulation
    Measure-HellfireEffects
    Measure-HellfireProviders
    Measure-HellfireRebuild 'rebuild'
    if ($Checkpoint) { Measure-HellfireRebuild 'rebuild.shared' }
    if ($Breakdown) { Measure-HellfireBreakdown }
    foreach ($tag in $compilers.Keys) {
        if ((Get-HellfireSources $roots[$tag]).sha256 -ne $report.tools[$tag].source_sha256) {
            throw "$tag sources changed during measurement."
        }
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

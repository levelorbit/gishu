#Requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Candidate,
    [string]$Source
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (!$Source) { $Source = Split-Path -Parent $PSScriptRoot }
$root = (Resolve-Path $Source).Path
$scratch = Join-Path ([IO.Path]::GetTempPath()) ('Hellfire test ' + [Guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $scratch
$tool = Join-Path $scratch 'hellfire.exe'
Copy-Item -LiteralPath $Candidate -Destination $tool
$oldPath = $env:PATH
$oldLocation = Get-Location
$utf8 = New-Object Text.UTF8Encoding($false)
function Test-Process([int]$Status, [string]$Match, [string]$Program, [string[]]$Arguments) {
    $out = & $Program @Arguments
    $code = $LASTEXITCODE
    $out = $out -join "`n"
    if ($code -ne $Status -or !$out.Contains($Match)) {
        throw "$Program $Arguments exited $code. Expected $Status and '$Match'. Got '$out'"
    }
    Write-Output "PASS  $([IO.Path]::GetFileName($Program)) $Arguments"
}
function Assert-Identical([string]$Left, [string]$Right) {
    $hash = (Get-FileHash $Left -Algorithm SHA256).Hash
    if ($hash -ne (Get-FileHash $Right -Algorithm SHA256).Hash) {
        throw "Different SHA-256 for $Left and $Right"
    }
    Write-Output "MATCH  $hash  $Left  $Right"
}
function Test-LanguageServer {
    $messages = @(
        '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}',
        '{',
        '{"jsonrpc":"2.0","method":"textDocument/didOpen","params":{"textDocument":{"uri":"file:///sample.hellfire","text":"fn broken() -> Int {","version":1,"languageId":"hellfire"}}}',
        '{"jsonrpc":"2.0","method":"textDocument/didChange","params":{"textDocument":{"uri":"file:///sample.hellfire","version":2},"contentChanges":[{"text":"fn sample() -> Int pure { return 7 }"}]}}',
        '{"jsonrpc":"2.0","id":2,"method":"textDocument/documentSymbol","params":{"textDocument":{"uri":"file:///sample.hellfire"}}}',
        '{"jsonrpc":"2.0","id":3,"method":"shutdown","params":null}',
        '{"jsonrpc":"2.0","method":"exit"}'
    )
    $process = New-Object Diagnostics.Process
    $process.StartInfo.FileName = $tool
    $process.StartInfo.Arguments = 'lsp'
    $process.StartInfo.UseShellExecute = $false
    $process.StartInfo.RedirectStandardInput = $true
    $process.StartInfo.RedirectStandardOutput = $true
    $null = $process.Start()
    try {
        $read = $process.StandardOutput.ReadToEndAsync()
        foreach ($message in $messages) {
            $size = $utf8.GetByteCount($message)
            $packet = $utf8.GetBytes("Content-Length: $size`r`n`r`n$message")
            $process.StandardInput.BaseStream.Write($packet, 0, $packet.Length)
        }
        $process.StandardInput.Close()
        if (!$process.WaitForExit(60000)) { $process.Kill(); throw 'Language server timeout' }
        $replies = $read.Result
        foreach ($field in '"code":-32700','"diagnostics":[{','"diagnostics":[]','"name":"sample"','"id":3,"result":null') {
            if (!$replies.Contains($field)) { throw "Missing $field in language server replies $replies" }
        }
        if ($process.ExitCode -ne 0) { throw 'Language server failed' }
        Write-Output 'PASS  Editor recovery, diagnostics, symbol outline and shutdown'
    } finally { $process.Dispose() }
}
try {
    Set-Location $scratch
    $env:PATH = $scratch
    $add = Join-Path $root 'examples\add.hellfire'
    $effects = Join-Path $root 'examples\effects.hellfire'
    $providers = Join-Path $root 'examples\providers.hellfire'
    $fakes = Join-Path $root 'examples\provider_fakes.hellfire'
    $swap = Join-Path $root 'examples\swap.hellfire'
    $calculator = Join-Path $root 'examples\calculator.hellfire'
    $integers = Join-Path $root 'tests\integer_paths.hellfire'
    Test-Process 0 '28334867789' $tool @('run',$integers)
    foreach ($pair in '0 -1','0 2','1 -9223372036854775808','1 3','2 -1','2 9223372036854775807') {
        $mode, $index = $pair.Split(' ')
        Test-Process 1 '"code":"Bounds"' $tool @('call',$integers,'read_item',$mode,$index,'ab','--json')
    }
    Test-Process 1 '"code":"Bounds"' $tool @('call',$integers,'read_item','2','1','x','--json')
    Test-Process 1 '"code":"Bounds"' $tool @('call',$integers,'edit_item','-1','--json')
    Test-Process 1 '"code":"Bounds"' $tool @('call',$integers,'edit_item','34','--json')
    Test-Process 1 '"path":["bounds_or_fault","typed_bounds"]' $tool @('call',$integers,'bounds_or_fault','0','--json')
    Test-Process 1 '"low":1,"high":1,"code":"Bounds","message":"Bounds","site":null}' $tool @('probe',$integers,'bounds_or_fault','--arg','index=0..1','--json')
    Test-Process 0 '"introduced":0' $tool @('check','--std',$calculator,'--against',$calculator,'--no-new-hosts','--json')
    Test-Process 0 'Built' $tool @('build','--std',$calculator,'--against',$calculator,'--no-new-hosts','--max-growth','0','-o','calculator.exe')
    Test-Process 0 '42' '.\calculator.exe' @('6 * 7')
    Test-Process 0 'windows-x64' $tool @('--version')
    Test-Process 0 'hellfire bench FILE --scenario NAME' $tool @('--help')
    Test-Process 0 'Built' $tool @('build',$add,'--entry','add','-o','my sum.exe')
    Test-Process 0 '42' '.\my sum.exe' @('19','23')
    Test-Process 0 '"result":42' $tool @('call',$add,'add','19','23','--json')
    Test-Process 0 'Built' $tool @('build',$add,'--entry','add','--library','-o','add.obj')
    Test-Process 0 '"target":"windows-x64"' $tool @('size',$add,'--entry','add','--json')
    Test-Process 0 '"status":"PASS"' $tool @('fmt',$effects,'--check','--json')
    Test-Process 0 '"status":"PASS"' $tool @('check',$effects,'--strict','--json')
    Test-Process 0 '"path":["main","require_month"]' $tool @('docs',$effects,'--json')
    Test-Process 0 '"title":"parse_int"' $tool @('docs','--json')
    Test-Process 2 'primary source file' $tool @('docs','--with','missing.hellfire','--json')
    Test-Process 2 'primary source file' $tool @('docs','--std','--json')
    Test-Process 2 'Unknown option --library for docs.' $tool @('docs',$effects,'--library','--json')
    Test-Process 2 'Unknown option --library for trace.' $tool @('trace',$effects,'--outline','--library','--json')
    Test-Process 0 '"title":"rotate"' $tool @('docs',(Join-Path $root 'examples\robot.hellfire'),'--with',(Join-Path $root 'examples\cube.hellfire'),'--json')
    Test-Process 1 '"code":"InvalidMonth"' $tool @('run',$effects,'13','--json')
    Test-Process 1 '"low":13,"high":14' $tool @('probe',$effects,'main','--arg','value=11..14','--save-failure','month.gtrace','--json')
    Test-Process 0 '"path":["main","require_month"],"path_kind":"static"' $tool @('replay','month.gtrace','--json')
    Test-Process 2 'ProgramMismatch' $tool @('replay','month.gtrace','--source',$add,'--json')
    Test-Process 0 '"complete":true' $tool @('probe',$effects,'main','--arg','value=1..2','--json')
    Test-Process 0 '"outputs":[1]' $tool @('simulate',$swap,'--call','swap()','--json')
    Test-Process 0 'Built' $tool @('build',$swap,'--profile','simulate','-o','swap.exe')
    Test-Process 0 '"outputs":[1]' '.\swap.exe' @('simulate','--call','swap()','--backend','bytecode','--json')
    $clock = "host fn os_now() -> Int`nfn helper() -> Int { return os_now() }`nfn main() -> Int pure { return helper() }`n"
    [IO.File]::WriteAllText((Join-Path $scratch 'clock.hellfire'), $clock, $utf8)
    foreach ($action in 'check','docs','run') {
        Test-Process 1 '"path":["main","helper","os_now"]' $tool @($action,'clock.hellfire','--json')
    }
    Test-Process 0 '"result":"kept original"' $tool @('run','--json','--with',$fakes,'--provide','os_now=fixed_clock','--provide','os_read=stored','--provide','os_save=decline',$providers,'notes')
    Test-Process 2 '"code":"MissingProvider"' $tool @('run','--json','--with',$fakes,'--provide','os_read=stored','--provide','os_save=decline',$providers,'notes')
    [IO.File]::WriteAllBytes((Join-Path $scratch 'invalid'), [byte[]]@(255,254))
    foreach ($path in 'invalid','.','missing') {
        Test-Process 1 '"path":["main","os_read"]' $tool @('run',$providers,$path,'--json')
    }
    $save = 'host fn os_save(path: Text, data: Text, replace: Bool) -> Bool' + "`n" +
            'fn main(path: Text) -> Bool uses(filesystem) fails(FileError) { return os_save(path, "replacement", true) }' + "`n"
    [IO.File]::WriteAllText((Join-Path $scratch 'save.hellfire'), $save, $utf8)
    Test-Process 0 'Built' $tool @('build','save.hellfire','-o','save.exe')
    $notes = Join-Path $scratch 'notes'
    [IO.File]::WriteAllText($notes, 'original', $utf8)
    $locked = [IO.File]::Open($notes, 'Open', 'Read', 'Read')
    try {
        $count = (Get-ChildItem -Force).Count
        Test-Process 0 'false' '.\save.exe' @('notes')
        if ([IO.File]::ReadAllText($notes) -ne 'original' -or (Get-ChildItem -Force).Count -ne $count) {
            throw 'A failed replacement damaged the existing file or leaked a temporary file'
        }
    } finally { $locked.Dispose() }
    Test-Process 0 'true' '.\save.exe' @('notes')
    if ([IO.File]::ReadAllText($notes) -ne 'replacement') { throw 'Replacement failed after unlock' }
    Test-Process 2 'OutputConflict' $tool @('build',$add,'--entry','add','-o','notes','--json')
    if ([IO.File]::ReadAllText($notes) -ne 'replacement') { throw 'Build overwrote existing data' }
    $wide = 'wide ' + [char]0x96ea + '.hellfire'
    $chains = 'fn main(x: Int, s: Text, flag: Bool) -> Int { if ' + ('flag or ' * 31999) +
        'flag { return byte_count(' + ('s + ' * 31999) + 's) } return ' + ('x + ' * 31999) + "x }`n"
    [IO.File]::WriteAllText((Join-Path $scratch $wide), $chains, $utf8)
    Test-Process 0 'Built' $tool @('build',$wide,'-o','chains.exe')
    Test-Process 0 '64000' '.\chains.exe' @('3',([string][char]0xe1),'true')
    Test-Process 0 '96000' '.\chains.exe' @('3','a','false')
    Test-Process 0 '"duplicate_of":0' $tool @('optimize',$add,'--entry','add','--candidate',$add,'--inputs','1,2','--json')
    Test-Process 0 '"status":"MATCH"' $tool @('compare',$add,'--against',$add,'--entry','add','--inputs','1,2','--max-slowdown-percent','1','--json')
    $model = [IO.File]::ReadAllText((Join-Path $root 'examples\guarded.hellfire')) +
        "`noptimize standalone { minimize binary_size preserve behavior }`n"
    [IO.File]::WriteAllText((Join-Path $scratch 'model.hellfire'), $model, $utf8)
    Test-Process 0 '"os":"Windows x64"' $tool @('bench','model.hellfire','--scenario','exact_limit','--json')
    $measure = @('--scenario','declined_requests','--inputs','71','--json')
    Test-Process 0 '"backend":"specialized"' $tool (@('optimize','model.hellfire','--specialize','--save-builds','trials') + $measure)
    $report = Get-Content -Raw 'trials\report.json' | ConvertFrom-Json
    if (!$report.complete -or $report.paths_tested -ne 49 -or $report.candidates.Count -ne 5) { throw 'Incomplete trial' }
    foreach ($row in $report.candidates) {
        if ($row.samples -ne 1000 -or !$row.equivalent) { throw "Missing measurements for $($row.backend)" }
    }
    Test-Process 0 '"charge":60' '.\trials\candidate-4.exe' @('71')
    Test-Process 0 'Built' $tool @('build','trials\candidate-4.hellfire','-o','specialized.exe')
    Assert-Identical '.\trials\candidate-4.exe' '.\specialized.exe'
    Test-Process 0 'Built' $tool @('build','model.hellfire','--profile','simulate','-o','model.exe')
    Test-Process 0 '"flags":"simulate, windows-x64,' '.\model.exe' @('bench','--scenario','exact_limit','--json')
    Test-Process 0 '"samples":1000' '.\model.exe' (@('optimize') + $measure)
    Test-LanguageServer
    Test-Process 0 'Built' $tool @('rebuild','--root',$root,'-o','stage1.exe')
    Test-Process 0 'Built' '.\stage1.exe' @('rebuild','--root',$root,'-o','stage2.exe')
    Test-Process 0 'Built' '.\stage2.exe' @('rebuild','--root',$root,'-o','stage3.exe')
    Assert-Identical $tool '.\stage1.exe'
    Assert-Identical '.\stage1.exe' '.\stage2.exe'
    Assert-Identical '.\stage2.exe' '.\stage3.exe'
    foreach ($target in @('macos-arm64','linux-x64','windows-x64')) {
        Test-Process 0 'Built' $tool @('rebuild','--root',$root,'--target',$target,'-o',$target)
        Test-Process 0 'Built' '.\stage3.exe' @('rebuild','--root',$root,'--target',$target,'-o',"again-$target")
        Assert-Identical $target "again-$target"
    }
    Test-Process 0 'Built' '.\stage3.exe' @('build',$add,'--entry','add','-o','rebuilt.exe')
    Assert-Identical '.\my sum.exe' '.\rebuilt.exe'
    Test-Process 0 '42' '.\rebuilt.exe' @('13','29')
    Test-Process 2 'OutputConflict' $tool @('build',$add,'--entry','add','--target','linux-x64','-o','rebuilt.exe','--json')
    Assert-Identical '.\my sum.exe' '.\rebuilt.exe'
    foreach ($directory in @('compiler','engine','runtime','std')) {
        Copy-Item -LiteralPath (Join-Path $root $directory) -Destination $scratch -Recurse
    }
    $null = New-Item -ItemType Directory -Path 'tools'
    Copy-Item -LiteralPath (Join-Path $root 'tools\compiler.sources') -Destination 'tools'
    $driver = Join-Path $scratch 'engine\standalone.hellfire'
    $code = [IO.File]::ReadAllText($driver).Replace('fn gs_tool(', 'fn gs_original_tool(')
    $code += [IO.File]::ReadAllText((Join-Path $root 'tests\embedded.hellfire'))
    $simulation = Join-Path $root 'tests\simulation'
    foreach ($file in Get-ChildItem -File "$simulation\*.hellfire", "$simulation\*\observe.hellfire") {
        $code += [IO.File]::ReadAllText($file.FullName)
    }
    $calls = "fn qa_units() -> Int {`n"
    $calls += "    indexed = qa_embedded_index()`n"
    foreach ($line in [IO.File]::ReadAllLines((Join-Path $root 'tests\unit.sources'))) {
        $name, $file = $line.Split(' ')
        $code += [IO.File]::ReadAllText((Join-Path $root $file))
        $calls += ('    ran_' + $name + ' = os_print(1, ' + $name + '() + "\n")') + [Environment]::NewLine
    }
    $calls += '    return os_print(1, "PASS  Compiler unit tests\n") }'
    [IO.File]::WriteAllText($driver, $code + $calls, $utf8)
    Test-Process 0 'Built' '.\stage3.exe' @('rebuild','-o','units.exe')
    Set-Location $root
    Test-Process 0 'PASS  Compiler unit tests' (Join-Path $scratch 'units.exe') @('@tests',$tool,$scratch)
} finally {
    $env:PATH = $oldPath
    Set-Location $oldLocation
    for ($i = 0; [IO.Directory]::Exists($scratch); $i++) {
        try { [IO.Directory]::Delete($scratch, $true) }
        catch {
            if ($i -ge 7) { throw }
            Start-Sleep -Milliseconds (10 -shl $i)
        }
    }
}

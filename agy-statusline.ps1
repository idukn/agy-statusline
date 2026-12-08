# Antigravity CLI (agy) custom statusline script for Windows PowerShell (5.1+) / PowerShell 7+
$ErrorActionPreference = 'SilentlyContinue'

try {
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [Console]::OutputEncoding = $utf8NoBom

    if (-not [Console]::IsInputRedirected) {
        exit 0
    }

    $reader = New-Object System.IO.StreamReader([Console]::OpenStandardInput(), $utf8NoBom)
    $rawInput = $reader.ReadToEnd()
    $reader.Dispose()
    if ($null -ne $rawInput) {
        $rawInput = $rawInput.Trim([char]0xFEFF, [char]0)
    }
    if ([string]::IsNullOrWhiteSpace($rawInput)) {
        exit 0
    }

    # [System.IO.File]::WriteAllText((Join-Path $env:TEMP 'agy-statusline-debug.json'), $rawInput, $utf8NoBom)

    $Margin = 2

    $fallbackCols = 0
    if ($env:COLUMNS) {
        $parsedCols = 0
        if ([int]::TryParse($env:COLUMNS, [ref]$parsedCols) -and $parsedCols -gt 0) {
            $fallbackCols = $parsedCols
        }
    }
    if ($fallbackCols -le 0) {
        try {
            $w = $Host.UI.RawUI.WindowSize.Width
            if ($w -gt 0) { $fallbackCols = [int]$w }
        } catch {}
    }
    if ($fallbackCols -le 0) {
        try {
            $w = [Console]::WindowWidth
            if ($w -gt 0) { $fallbackCols = [int]$w }
        } catch {}
    }

    $data = $rawInput | ConvertFrom-Json
    if ($null -eq $data) {
        exit 0
    }

    function Get-Prop {
        param($Obj, [string]$Name)
        if ($null -eq $Obj) { return $null }
        if ($Obj -is [System.Collections.IDictionary]) {
            if ($Obj.Contains($Name)) { return $Obj[$Name] }
            return $null
        }
        $prop = $Obj.PSObject.Properties[$Name]
        if ($null -ne $prop) { return $prop.Value }
        return $null
    }

    function Test-IsObject {
        param($Val)
        if ($null -eq $Val) { return $false }
        if ($Val -is [System.Management.Automation.PSCustomObject]) { return $true }
        if ($Val -is [System.Collections.IDictionary]) { return $true }
        return $false
    }

    function Test-IsNumber {
        param($Val)
        if ($null -eq $Val) { return $false }
        return ($Val -is [byte] -or $Val -is [sbyte] -or
                $Val -is [int16] -or $Val -is [uint16] -or
                $Val -is [int32] -or $Val -is [uint32] -or
                $Val -is [int64] -or $Val -is [uint64] -or
                $Val -is [single] -or $Val -is [double] -or $Val -is [decimal])
    }

    $esc = [string][char]27
    $rst = "${esc}[0m"
    $dim = "${esc}[2m"
    $cyan = "${esc}[36m"
    $green = "${esc}[32m"
    $yellow = "${esc}[33m"
    $red = "${esc}[1;31m"
    $dot = [string][char]0x00B7
    $sep = "${dim} ${dot} ${rst}"

    $mode = $null
    foreach ($k in @('cycle_mode', 'execution_mode', 'agent_mode', 'mode')) {
        $v = Get-Prop $data $k
        if ($null -ne $v) { $mode = $v; break }
    }

    $modelProp = Get-Prop $data 'model'
    $modelName = $null
    $modelId = ''
    if (Test-IsObject $modelProp) {
        $dn = Get-Prop $modelProp 'display_name'
        $mid = Get-Prop $modelProp 'id'
        if ($null -ne $dn) { $modelName = $dn } elseif ($null -ne $mid) { $modelName = $mid }
        if ($null -ne $mid) { $modelId = [string]$mid }
    } elseif ($modelProp -is [string]) {
        $modelName = $modelProp
    }

    $effort = $null
    if (Test-IsObject $modelProp) {
        $effort = Get-Prop $modelProp 'effort'
    }
    if ($null -eq $effort) {
        $effort = Get-Prop $data 'effort'
    }

    $orchProp = Get-Prop $data 'orchestrator'
    $isOrch = $false
    if (Test-IsObject $orchProp) {
        $orchEnabled = Get-Prop $orchProp 'enabled'
        if (($orchEnabled -is [bool]) -and $orchEnabled) { $isOrch = $true }
    } elseif (($orchProp -is [bool]) -and $orchProp) {
        $isOrch = $true
    }
    $modelNameStr = if ($modelName -is [string]) { $modelName } else { '' }
    $showOrch = $isOrch -and (-not ($modelNameStr -imatch 'orchestrator'))

    $statusParts = New-Object System.Collections.Generic.List[string]
    if (($mode -is [string]) -and $mode.Length -gt 0) {
        $statusParts.Add("${cyan}${mode}${rst}")
    }
    if ($showOrch) {
        $statusParts.Add('Orchestrator')
    }
    if (($modelName -is [string]) -and $modelName.Length -gt 0) {
        $statusParts.Add($modelName)
    }
    if (($effort -is [string]) -and $effort.Length -gt 0) {
        $statusParts.Add("${dim}${effort}${rst}")
    }

    $is3p = ("${modelNameStr} ${modelId}") -imatch 'claude|gpt|sonnet|opus|3p'

    $quotaProp = Get-Prop $data 'quota'
    $allBuckets = New-Object System.Collections.Generic.List[object]
    if (Test-IsObject $quotaProp) {
        $entries = @()
        if ($quotaProp -is [System.Collections.IDictionary]) {
            foreach ($key in $quotaProp.Keys) {
                $entries += [PSCustomObject]@{ Key = [string]$key; Value = $quotaProp[$key] }
            }
        } else {
            foreach ($prop in $quotaProp.PSObject.Properties) {
                $entries += [PSCustomObject]@{ Key = [string]$prop.Name; Value = $prop.Value }
            }
        }

        foreach ($entry in $entries) {
            $val = $entry.Value
            if (-not (Test-IsObject $val)) { continue }
            $disabled = Get-Prop $val 'disabled'
            if (($disabled -is [bool]) -and $disabled) { continue }

            $remFrac = Get-Prop $val 'remaining_fraction'
            $remPct = Get-Prop $val 'remaining_percentage'
            $usedPct = Get-Prop $val 'used_percentage'
            if ((Test-IsNumber $remFrac) -or (Test-IsNumber $remPct) -or (Test-IsNumber $usedPct)) {
                $allBuckets.Add($entry)
            }
        }
    }

    $preferredBuckets = New-Object System.Collections.Generic.List[object]
    foreach ($b in $allBuckets) {
        if ($is3p) {
            if ($b.Key -imatch '3p|claude|gpt') { $preferredBuckets.Add($b) }
        } else {
            if ($b.Key -imatch 'gemini') { $preferredBuckets.Add($b) }
        }
    }

    $selectedBuckets = if ($preferredBuckets.Count -gt 0) { $preferredBuckets } else { $allBuckets }

    $sortedBuckets = @($selectedBuckets | Sort-Object -Property @(
        @{ Expression = {
            if ($_.Key -imatch '5h|five_hour') { 0 }
            elseif ($_.Key -imatch 'weekly|7d|seven_day') { 1 }
            else { 2 }
        } },
        @{ Expression = { $_.Key } }
    ))

    $nowUtc = [DateTimeOffset]::UtcNow
    $nowUnix = $nowUtc.ToUnixTimeMilliseconds() / 1000.0

    $quotaParts = New-Object System.Collections.Generic.List[string]
    foreach ($b in $sortedBuckets) {
        $key = $b.Key
        $val = $b.Value

        $label = if ($key -imatch '5h|five_hour') { '5h' }
                 elseif ($key -imatch 'weekly|7d|seven_day') { 'weekly' }
                 else { $key }

        $remFrac = Get-Prop $val 'remaining_fraction'
        $remPct = Get-Prop $val 'remaining_percentage'
        $usedPct = Get-Prop $val 'used_percentage'

        $rawPct = if (Test-IsNumber $remFrac) {
            [double]$remFrac * 100.0
        } elseif (Test-IsNumber $remPct) {
            [double]$remPct
        } else {
            100.0 - [double]$usedPct
        }

        $pct = [int][Math]::Round($rawPct, [MidpointRounding]::AwayFromZero)
        if ($pct -lt 0) { $pct = 0 }
        elseif ($pct -gt 100) { $pct = 100 }

        $resetSec = $null
        if ($label -eq 'weekly' -or $label -eq '5h') {
            $rInSec = Get-Prop $val 'reset_in_seconds'
            $rTime = Get-Prop $val 'reset_time'
            $rAt = Get-Prop $val 'resets_at'

            if (Test-IsNumber $rInSec) {
                $resetSec = [double]$rInSec
            } elseif ($rTime -is [DateTimeOffset]) {
                $resetSec = ($rTime.ToUniversalTime() - $nowUtc).TotalSeconds
            } elseif ($rTime -is [DateTime]) {
                $dtUtc = if ($rTime.Kind -eq [DateTimeKind]::Unspecified) {
                    [DateTime]::SpecifyKind($rTime, [DateTimeKind]::Utc)
                } else {
                    $rTime.ToUniversalTime()
                }
                $resetSec = ([DateTimeOffset]$dtUtc - $nowUtc).TotalSeconds
            } elseif ($rTime -is [string] -and $rTime.Length -gt 0) {
                try {
                    $dto = [DateTimeOffset]::Parse(
                        $rTime,
                        [System.Globalization.CultureInfo]::InvariantCulture,
                        [System.Globalization.DateTimeStyles]::RoundtripKind
                    )
                    $resetSec = ($dto.ToUniversalTime() - $nowUtc).TotalSeconds
                } catch {
                    $resetSec = $null
                }
            } elseif (Test-IsNumber $rAt) {
                $resetSec = [double]$rAt - $nowUnix
            }
        }

        $resetSuffix = ''
        if ((Test-IsNumber $resetSec) -and $resetSec -gt 0) {
            $s = [long][Math]::Floor([double]$resetSec)
            if ($label -eq 'weekly') {
                $d = [long][Math]::Floor($s / 86400)
                $h = [long][Math]::Floor(($s - ($d * 86400)) / 3600)
                if ($d -gt 0) { $resetSuffix = "${dim} (${d}d${h}h)${rst}" }
                elseif ($h -gt 0) { $resetSuffix = "${dim} (${h}h)${rst}" }
                else { $resetSuffix = "${dim} (<1h)${rst}" }
            } else {
                $h = [long][Math]::Floor($s / 3600)
                $m = [long][Math]::Floor(($s - ($h * 3600)) / 60)
                if ($h -gt 0) { $resetSuffix = "${dim} (${h}h${m}m)${rst}" }
                elseif ($m -gt 0) { $resetSuffix = "${dim} (${m}m)${rst}" }
                else { $resetSuffix = "${dim} (<1m)${rst}" }
            }
        }

        if ($pct -ge 50) {
            $quotaParts.Add("${dim}${label} ${rst}${green}${pct}%${rst}${resetSuffix}")
        } elseif ($pct -ge 20) {
            $quotaParts.Add("${dim}${label} ${rst}${yellow}${pct}%${rst}${resetSuffix}")
        } else {
            $quotaParts.Add("${red}${label} ${pct}%${rst}${resetSuffix}")
        }
    }

    $allParts = New-Object System.Collections.Generic.List[string]
    foreach ($p in $statusParts) { $allParts.Add($p) }
    foreach ($p in $quotaParts) { $allParts.Add($p) }
    $right = $allParts -join $sep

    $agentState = Get-Prop $data 'agent_state'
    $left = if ($agentState -eq 'working' -or $agentState -eq 'tool_use' -or $agentState -eq 'reviewing') {
        "${dim}esc to cancel${rst}"
    } else {
        "${dim}? for shortcuts${rst}"
    }

    $ansiRegex = "${esc}\[[0-9;]*m"
    $leftLen = ([regex]::Replace($left, $ansiRegex, '')).Length
    $rightLen = ([regex]::Replace($right, $ansiRegex, '')).Length

    $rawWidth = $fallbackCols
    foreach ($wk in @('terminal_width', 'width', 'columns')) {
        $wv = Get-Prop $data $wk
        if ((Test-IsNumber $wv) -and ([double]$wv -gt 0)) {
            $rawWidth = [int][Math]::Floor([double]$wv)
            break
        }
    }

    $availWidth = if ($rawWidth -gt $Margin) { $rawWidth - $Margin } else { 0 }

    $output = if ($right -eq '') {
        $left
    } elseif ($availWidth -gt ($leftLen + $rightLen + 1)) {
        $left + (' ' * ($availWidth - $leftLen - $rightLen)) + $right
    } elseif ($availWidth -gt $rightLen) {
        (' ' * ($availWidth - $rightLen)) + $right
    } elseif ($availWidth -gt 0) {
        $right
    } else {
        $left + '  ' + $right
    }

    [Console]::Out.WriteLine($output)
} catch {
    exit 0
}

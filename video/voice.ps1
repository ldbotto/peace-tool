# Reads narration.json aloud with a voice built into Windows: one WAV per sentence in video/voice/.
#   powershell -ExecutionPolicy Bypass -File video/voice.ps1 [-Voice Zira|Mark|David]
# To use a person's voice instead, put their WAV files (48 kHz or any rate) in video/voice/ under the same names.
param([string]$Voice = 'Zira', [string]$Out = "$PSScriptRoot\voice")
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Runtime.WindowsRuntime
[void][Windows.Media.SpeechSynthesis.SpeechSynthesizer,Windows.Media.SpeechSynthesis,ContentType=WindowsRuntime]
$asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
$s = New-Object Windows.Media.SpeechSynthesis.SpeechSynthesizer
$s.Voice = [Windows.Media.SpeechSynthesis.SpeechSynthesizer]::AllVoices | Where-Object { $_.DisplayName -like "*$Voice*" } | Select-Object -First 1
$s.Options.SpeakingRate = 1.06
[void](New-Item -ItemType Directory -Force $Out)
$lines = [IO.File]::ReadAllText("$PSScriptRoot\narration.json", [Text.Encoding]::UTF8) | ConvertFrom-Json
foreach ($l in $lines) {
  $t = if ($l.Count -gt 2) { $l[2] } else { $l[1] -replace '<[^>]+>', '' }
  $task = $asTask.MakeGenericMethod([Windows.Media.SpeechSynthesis.SpeechSynthesisStream]).Invoke($null, @($s.SynthesizeTextToStreamAsync($t)))
  $task.Wait(); $st = [System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($task.Result)
  $f = [IO.File]::Create("$Out\$($l[0]).wav"); $st.CopyTo($f); $f.Close()
}
"$($lines.Count) sentences, $($s.Voice.DisplayName)"

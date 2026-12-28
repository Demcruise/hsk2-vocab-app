param([string]$Json,[string]$Out)
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null=[Windows.Media.SpeechSynthesis.SpeechSynthesizer,Windows.Media.SpeechSynthesis,ContentType=WindowsRuntime]
$null=[Windows.Storage.Streams.DataReader,Windows.Storage.Streams,ContentType=WindowsRuntime]
$as=([System.WindowsRuntimeSystemExtensions].GetMethods()|?{$_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'})[0]
function Wait-Op($op,$t){$k=$as.MakeGenericMethod($t).Invoke($null,@($op));$k.Wait();$k.Result}
$s=New-Object Windows.Media.SpeechSynthesis.SpeechSynthesizer
$all=[Windows.Media.SpeechSynthesis.SpeechSynthesizer]::AllVoices
foreach($l in (Get-Content $Json -Raw -Encoding UTF8|ConvertFrom-Json)){
  $s.Voice=$all|?{$_.DisplayName -like "*$($l.voice)*"}|Select -First 1
  $s.Options.SpeakingRate=$l.rate; $s.Options.AudioPitch=$l.pitch
  $r=Wait-Op ($s.SynthesizeTextToStreamAsync($l.text)) ([Windows.Media.SpeechSynthesis.SpeechSynthesisStream])
  $d=New-Object Windows.Storage.Streams.DataReader($r.GetInputStreamAt(0)); $null=Wait-Op ($d.LoadAsync([uint32]$r.Size)) ([uint32])
  $b=New-Object byte[] $r.Size; $d.ReadBytes($b); [IO.File]::WriteAllBytes("$Out\$($l.id).wav",$b)
}

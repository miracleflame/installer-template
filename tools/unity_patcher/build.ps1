# Zostavi cz_patcher (PyInstaller onedir) + data s manifestom do <Out>.
# Pouzitie (z korena repozitara lokalizacie, GitHub Actions nastavi TEMPLATE_DIR):
#   & "$env:TEMPLATE_DIR/tools/unity_patcher/build.ps1" -Source "1.1.4.0(1349)" -Out installer/_build `
#       -Version "1.1.4.0 (1349)" -DataDir Replaced_Data -Title "Replaced - cestina"
param(
  [Parameter(Mandatory)] [string] $Source,
  [Parameter(Mandatory)] [string] $Out,
  [string] $Version = '',
  [string] $DataDir = '',
  [string] $Title = 'Cestina'
)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
python -m pip install --upgrade pip
python -m pip install -r "$here/requirements.txt"
$args2 = @("$here/build_manifest.py", $Source, '--out', "$Out/data", '--data-dir', $DataDir, '--title', $Title)
if ($Version) { $args2 += @('--version', $Version) }
python @args2
if ($LASTEXITCODE) { exit $LASTEXITCODE }
python -m PyInstaller --noconfirm --clean --onedir --console `
  --name cz_patcher `
  --distpath "$Out/dist" --workpath "$Out/work" --specpath "$Out" `
  --collect-all UnityPy --collect-all TypeTreeGeneratorAPI --collect-all etcpak `
  --collect-all texture2ddecoder --collect-all astc_encoder --collect-all tpk_ar `
  --collect-all fmod_toolkit --collect-all archspec `
  "$here/cz_patcher.py"
if ($LASTEXITCODE) { exit $LASTEXITCODE }
if (Test-Path "$Out/patcher") { Remove-Item -Recurse -Force "$Out/patcher" }
Move-Item "$Out/dist/cz_patcher" "$Out/patcher"
# overi, ze zabalene exe nacita nativne kniznice
& "$Out/patcher/cz_patcher.exe" selftest
if ($LASTEXITCODE) { exit $LASTEXITCODE }

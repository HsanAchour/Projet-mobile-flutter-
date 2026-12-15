# Lance MiniShop avec l'assistant IA Gemini.
# La clé n'est JAMAIS écrite dans le code : elle est lue depuis la variable
# d'environnement GEMINI_API_KEY et passée à Flutter avec --dart-define.
#
# Usage :
#   $env:GEMINI_API_KEY = "votre_cle"      # une fois par terminal
#   .\run_gemini.ps1                       # émulateur Android par défaut
#   .\run_gemini.ps1 -Device edge          # version web dans Edge
#   .\run_gemini.ps1 -Model gemini-3.5-flash # autre modèle Gemini
param(
    [string]$Device = "emulator-5554",
    [string]$Model = ""
)

if (-not $env:GEMINI_API_KEY) {
    Write-Host "GEMINI_API_KEY n'est pas définie." -ForegroundColor Yellow
    Write-Host "Créez une clé sur https://aistudio.google.com/apikey puis :"
    Write-Host '  $env:GEMINI_API_KEY = "votre_cle"'
    exit 1
}

$flutterArgs = @("run", "-d", $Device, "--dart-define=GEMINI_API_KEY=$env:GEMINI_API_KEY")
if ($Model) { $flutterArgs += "--dart-define=GEMINI_MODEL=$Model" }
flutter @flutterArgs

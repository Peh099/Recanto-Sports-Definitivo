param(
	[string]$Godot = "$env:APPDATA/Godot-Manager/versions/4.7.2-stable/Godot_v4.7.2-stable_win64_console.exe",
	[ValidateSet("Vulkan", "OpenGL", "D3D12", "ANGLE")]
	[string]$Renderer = "Vulkan",
	[switch]$Diagnostico
)

$ErrorActionPreference = "Stop"
if (-not (Test-Path -LiteralPath $Godot -PathType Leaf)) {
	throw "Godot não encontrado. Informe o executável com -Godot."
}

$projectPath = Split-Path -Parent $PSScriptRoot
$graphicsArgs = switch ($Renderer) {
	"Vulkan" { "--rendering-method", "forward_plus", "--rendering-driver", "vulkan" }
	"OpenGL" { "--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3" }
	"ANGLE" { "--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3_angle" }
	"D3D12" { "--rendering-method", "forward_plus", "--rendering-driver", "d3d12" }
}
$diagnosticArgs = @()
if ($Diagnostico) {
	$diagnosticArgs = @("--dev-capture")
	Write-Host "O jogo vai salvar um quadro em $env:TEMP\recanto-dev-menu.png."
}
Push-Location -LiteralPath $projectPath
try {
	& $Godot --path $projectPath @graphicsArgs --single-window --disable-vsync `
		--windowed --resolution 1280x720 res://game/ui/menu.tscn -- --dev --take-focus --grab-mouse --window 1280x720 @diagnosticArgs
} finally {
	Pop-Location
}
exit $LASTEXITCODE

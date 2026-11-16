#!/usr/bin/env bash
# Runs a capture tool of tools/ without opening a window on your screen.
#
#   tools/rodar_oculto.sh tools/captura_drible.gd <pasta-de-saida> [mais argumentos]
#
# With Xvfb installed (sudo apt install xvfb) the game renders on a virtual
# display that nobody sees, still on the GPU (about as fast as a window).
# Without it, the window opens as before, but without taking the keyboard
# focus (tools/janela_oculta.gd).
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot4}"
TOOL="$1"
shift
ARGS=(--path . --windowed --resolution 1280x720 -s "res://$TOOL")
if [ "$#" -gt 0 ]; then
	ARGS+=(-- "$@")
fi
if command -v xvfb-run >/dev/null 2>&1; then
	# The GPU's Vulkan driver renders into the virtual display (NVIDIA does);
	# RODAR_OCULTO_SOFTWARE=1 forces the slower software driver (lavapipe).
	LVP="/usr/share/vulkan/icd.d/lvp_icd.json"
	if [ "${RODAR_OCULTO_SOFTWARE:-0}" = "1" ] && [ -f "$LVP" ]; then
		export VK_ICD_FILENAMES="$LVP"
	fi
	exec xvfb-run -a -s "-screen 0 1920x1080x24" "$GODOT" "${ARGS[@]}"
fi
echo "rodar_oculto: Xvfb não instalado (sudo apt install xvfb); a janela vai abrir, sem pegar o foco." >&2
exec "$GODOT" "${ARGS[@]}"

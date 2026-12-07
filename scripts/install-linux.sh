#!/usr/bin/env bash
set -euo pipefail

project_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
binary="$project_dir/target/release/hopscot"
test -x "$binary" || { echo 'Build the KDE release before installing.' >&2; exit 1; }
install -Dm755 "$binary" "$HOME/.local/bin/hopscot"
install -Dm644 "$project_dir/lan-mouse-gtk/resources/io.github.revanthlol.Hopscot.svg" \
    "$HOME/.local/share/icons/hicolor/scalable/apps/io.github.revanthlol.Hopscot.svg"
install -Dm644 "$project_dir/LICENSE" "$HOME/.local/share/hopscot/LICENSE"
install -Dm644 "$project_dir/README.md" "$HOME/.local/share/hopscot/SOURCE-README.md"
mkdir -p "$HOME/.local/share/applications"
python3 - "$project_dir/io.github.revanthlol.Hopscot.desktop" "$HOME/.local/bin/hopscot" "$HOME/.local/share/applications/io.github.revanthlol.Hopscot.desktop" <<'PY'
from pathlib import Path
import sys
source, binary, output = sys.argv[1:]
# Desktop Exec has its own escaping rules, including literal percent characters.
escaped = binary.replace('\\', '\\\\').replace('"', '\\"').replace('`', '\\`').replace('$', '\\$').replace('%', '%%')
lines = Path(source).read_text().splitlines()
Path(output).write_text('\n'.join(f'Exec="{escaped}"' if line.startswith('Exec=') else line for line in lines) + '\n', encoding='utf-8')
PY
if command -v update-desktop-database >/dev/null; then
    update-desktop-database "$HOME/.local/share/applications"
fi
echo "Installed $HOME/.local/bin/hopscot and the Hopscot application-menu entry."
echo 'No autostart enabled. Existing configuration and pairing identity were preserved.'

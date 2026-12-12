# Optional analysis tools

Start with the [build and verification dependencies](mame-bringup.md#2-full-development-and-verification).
The extra tools below are for reverse engineering. The emulator and quick
checks run without the analysis environment.

## Python environment

From the repository root, create a virtual environment outside the checkout.
The [pinned packages](../requirements-analysis.txt) cover signal processing,
ELF and MIPS analysis, packet formats, serial experiments and plots.

```sh
venv="$HOME/.venvs/magic-cap"
python3 -m venv "$venv"
"$venv/bin/python" -m pip install -r requirements-analysis.txt
"$venv/bin/python" -m pip check
"$venv/bin/python" tools/sound_regression.py --help
```

If a package appears to be missing, check which interpreter runs the script
with `python3 -c 'import sys; print(sys.executable)'`. Install packages with
that interpreter’s `-m pip` inside the environment. Avoid mixing system and
Homebrew binary extensions through `PYTHONPATH`.

## Ghidra

The original analysis used [Ghidra 12.1.2](https://github.com/NationalSecurityAgency/ghidra/releases/tag/Ghidra_12.1.2_build)
and a 64-bit JDK 21. The verified archive
`ghidra_12.1.2_PUBLIC_20260605.zip` had SHA-256
`b62e81a0390618466c019c60d8c2f796ced2509c4c1aea4a37644a77272cf99d`.

Set `GHIDRA_HOME` to the unpacked directory. Run
`"$GHIDRA_HOME/ghidraRun"` for the GUI or
`"$GHIDRA_HOME/support/analyzeHeadless"` for batch imports.
See [static analysis](memory-map.md#reproducing-the-static-analysis)
for the DataRover address layout.

## Working with evidence

- Use MIPS cross-binutils for ELF symbols and disassembly, and `pahole`
  to check structure offsets against DWARF data.
- Use `tshark` or Scapy on saved traces and synthetic packets.
- Keep ROMs, package bytes, disk images and reconstructible deltas outside
  Git. Record hashes, offsets and observations so others can reproduce them.

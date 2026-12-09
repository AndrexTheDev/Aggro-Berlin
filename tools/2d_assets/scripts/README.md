# 2D-Beschriftungs- und Atlas-Builder

Zielpfad für reproduzierbare Python-Skripte mit Pillow oder Cairo, die statische Straßenschilder, Haltestellen-Aushänge, Fahrpläne und Zieltafeln als PNG oder kompakten Atlas erzeugen. Dynamische Texte/Zeiten bleiben Godot-Text; Blender wird nicht für Textgeometrie oder Rasterbeschriftung verwendet.

Noch kein 2D-Builder vorhanden. Ausgaben gehören nach `assets/textures/generated/signage/`; temporäre Dateien nach `.cache/`. Jede Textur muss Format, Pixelmaße, Atlas-Regionen, Schrift-/Lizenzquelle und Skalierungs-/Filterregel protokollieren.

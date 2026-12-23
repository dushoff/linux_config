#!/usr/bin/env python3
## rofi menu: pick an audio output (or input with -i) and make it the default.
## Lists each usable port of each device (e.g., built-in Speakers vs Headphones),
## and offers to switch a card back to analog if it's in HDMI/off mode
## (the job analogOut.sh used to do from a key).
## Moves currently playing/recording streams to the new device.
## Usage: audioMenu.sh [-i]

import json, subprocess, sys

kind = "source" if "-i" in sys.argv[1:] else "sink"

def pactl(*args):
	return subprocess.run(["pactl", *args], capture_output=True, text=True).stdout

def pjson(*args):
	return json.loads(pactl("-f", "json", "list", *args) or "[]")

cur = pactl("get-default-" + kind).strip()
devs = [d for d in pjson(kind + "s") if not d["name"].endswith(".monitor")]

entries = []  ## (label, action)
for d in devs:
	ports = [p for p in d["ports"] if p["availability"] != "not available"]
	if not ports:
		ports = [None]
	for p in ports:
		active = d["name"] == cur and (p is None or p["name"] == d["active_port"])
		label = d["description"]
		if p is not None and len(d["ports"]) > 1:
			label += ": " + p["description"]
		entries.append(("* " + label if active else "  " + label,
			("dev", d["name"], p and p["name"])))

## Cards with an available analog profile that currently give no device of this kind
have = {d["properties"].get("device.name") for d in devs}
want = "output:analog-stereo" if kind == "sink" else "input:analog-stereo"
for c in pjson("cards"):
	if c["name"] in have:
		continue
	for prof, info in c["profiles"].items():
		if info.get("available") and want in prof.split("+") and "hdmi" not in prof:
			best = "output:analog-stereo+input:analog-stereo"
			if best in c["profiles"] and c["profiles"][best].get("available"):
				prof = best
			desc = c["properties"].get("device.description", c["name"])
			entries.append(("  " + desc + " (switch to analog)", ("card", c["name"], prof)))
			break

menu = "\n".join(label for label, _ in entries)
r = subprocess.run(["rofi", "-dmenu", "-i", "-format", "i", "-p", "audio " + kind],
	input=menu, capture_output=True, text=True)
if r.returncode != 0 or not r.stdout.strip():
	sys.exit(0)
label, (what, name, extra) = entries[int(r.stdout.strip())]

if what == "card":
	pactl("set-card-profile", name, extra)
	base = name.removeprefix("alsa_card.")
	name = ("alsa_output." if kind == "sink" else "alsa_input.") + base + ".analog-stereo"
	extra = None

pactl("set-default-" + kind, name)
if extra:
	pactl("set-" + kind + "-port", name, extra)

if kind == "sink":
	for line in pactl("list", "short", "sink-inputs").splitlines():
		pactl("move-sink-input", line.split("\t")[0], name)
else:
	for line in pactl("list", "short", "source-outputs").splitlines():
		pactl("move-source-output", line.split("\t")[0], name)

subprocess.run(["notify-send", "-t", "2000", "Audio " + kind, label.strip("* ").strip()])

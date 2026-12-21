#!/bin/bash
## critter name image seconds [text…]
## Log "name seconds text ## HH:MM" to the report, wait, then raise a critical
## notification and the image, and log "name done: HH:MM".
## The start line can be run again as a command.
## Starting a critter cancels any pending one; leave runs `pkill -x critter.sh` (nocritter) too.

[ $# -ge 3 ] || { echo "usage: critter name image seconds [text…]" >&2; exit 1; }
name=$1; image=$2; secs=$3; shift 3

## nocritter, sparing ourselves: a new critter replaces any pending one
pgrep -x critter.sh | grep -vx $$ | xargs -r kill
label="$name $secs${*:+ $*}"

## vsave, then add a line to the report (.baliases functions aren't visible here)
reportline() {
	for instance in $(vim --serverlist); do
		vim --servername $instance --remote-send $'\e:wa\n'
	done
	printf '%s\n' "$1" >> "${report:-$HOME/terminal/dirs/Planning/report.md}"
}

reportline "$label ## $(date +%H:%M)"
set=$(date +%H:%M)
sleep "$secs"
notify-send -u critical "$label" "set at $set"
feh -F --auto-zoom --start-at "$image" &
reportline "$name done: $(date +%H:%M)"

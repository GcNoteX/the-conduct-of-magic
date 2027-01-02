class_name AudioBuses
extends RefCounted

## Names of the audio buses in default_bus_layout.tres, so code never spells them out. Each one
## sends to Master, which has a limiter, so a settings menu can set their volumes apart.

const MASTER := &"Master"
const MUSIC := &"Music"
## Things that happen in the world, such as coins and footsteps
const SFX := &"SFX"
## Buttons and panels
const INTERFACE := &"Interface"
## Sounds of a place that go on and on, such as a river
const AMBIENCE := &"Ambience"

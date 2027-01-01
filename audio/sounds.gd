class_name Sounds
extends RefCounted

## Every short sound in the game, so code never spells out a path. Play one with
## SoundPlayer.play(Sounds.COINS_PAID).

# Buttons and panels
const BUTTON_HOVER: SoundEffect = preload("res://audio/effects/button_hover.tres")
const BUTTON_PRESS: SoundEffect = preload("res://audio/effects/button_press.tres")
const PANEL_OPEN: SoundEffect = preload("res://audio/effects/panel_open.tres")
const PANEL_CLOSE: SoundEffect = preload("res://audio/effects/panel_close.tres")

# Trading
const COINS_PAID: SoundEffect = preload("res://audio/effects/coins_paid.tres")
const COINS_EARNED: SoundEffect = preload("res://audio/effects/coins_earned.tres")
## Something goes into the bag or out of it
const GOODS: SoundEffect = preload("res://audio/effects/goods.tres")
const STALL_SET_UP: SoundEffect = preload("res://audio/effects/stall_set_up.tres")
const STALL_PACKED: SoundEffect = preload("res://audio/effects/stall_packed.tres")
const VISITOR_ARRIVES: SoundEffect = preload("res://audio/effects/visitor_arrives.tres")
const OFFER_RIGHT: SoundEffect = preload("res://audio/effects/offer_right.tres")
const OFFER_WRONG: SoundEffect = preload("res://audio/effects/offer_wrong.tres")
const WRITTEN_DOWN: SoundEffect = preload("res://audio/effects/written_down.tres")

# Quests and days
const QUEST_STEP: SoundEffect = preload("res://audio/effects/quest_step.tres")
const QUEST_DONE: SoundEffect = preload("res://audio/effects/quest_done.tres")
const SOMETHING_LEARNED: SoundEffect = preload("res://audio/effects/something_learned.tres")
const HOUSE_BOUGHT: SoundEffect = preload("res://audio/effects/house_bought.tres")
const FALLING_ASLEEP: SoundEffect = preload("res://audio/effects/falling_asleep.tres")
const WAKING_UP: SoundEffect = preload("res://audio/effects/waking_up.tres")

# Enchanting
const REAGENT_IN: SoundEffect = preload("res://audio/effects/reagent_in.tres")
const REAGENT_OUT: SoundEffect = preload("res://audio/effects/reagent_out.tres")
## Its takes are the notes of a rising scale
const THREAD_DRAWN: SoundEffect = preload("res://audio/effects/thread_drawn.tres")
## The same scale, softer
const THREAD_UNDONE: SoundEffect = preload("res://audio/effects/thread_undone.tres")
const ENCHANTMENT_LIT: SoundEffect = preload("res://audio/effects/enchantment_lit.tres")
const RUNE_WRONG: SoundEffect = preload("res://audio/effects/rune_wrong.tres")
const ITEM_ENCHANTED: SoundEffect = preload("res://audio/effects/item_enchanted.tres")

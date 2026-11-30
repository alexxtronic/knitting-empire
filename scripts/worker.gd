extends "res://scripts/villager.gd"
## A granny or a kid she can hire (scripts/workers.gd, data/workers.json): a villager body that lists its
## own menu (main._actions_for asks ke_actions first), like the townsfolk. Never in main.villagers, so no
## story scene, gift, job, request or sale reaches them.

var crew: Node # workers.gd
var kind := "" # "granny" or "kid"
var look := "" # the character it wears (data/characters.json): granny, kid_girl, kid_boy
var hired := false
# a kid's round (workers.gd _kid_step): idle, to_animal, working, carrying, returning
var state := "idle"
var dest := Vector3.ZERO # where it's walking to
var animal: Node3D = null # the one it's shearing or combing
var for_granny := "" # who it's carrying yarn to
var carry := {} # item id -> count it's carrying
var until := 0.0 # real seconds (Time) a step ends by
var wander_at := 0.0 # downtown: real seconds before it strolls somewhere else


func ke_actions() -> Array:
	return crew.actions(self)


func ke_action(id: String) -> void:
	crew.action(self, id)

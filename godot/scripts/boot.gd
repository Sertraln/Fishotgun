extends Node
## La première scène, vide et donc immédiate : l'accueil et son village se chargent derrière l'écran de chargement.

func _ready() -> void:
	Transition.start_game.call_deferred()

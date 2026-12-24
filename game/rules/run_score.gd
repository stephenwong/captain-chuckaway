class_name RunScore
extends RefCounted
## Scrap and chains for one run.

var scrap: int = 0
var chain: int = 0
var best_chain: int = 0


func crush(values: Array[int]) -> void:
	chain += 1
	best_chain = maxi(best_chain, chain)
	for value: int in values:
		scrap += value * chain


func end_chain() -> void:
	chain = 0

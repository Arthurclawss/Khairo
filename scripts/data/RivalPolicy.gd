class_name RivalPolicy
extends Resource

## Rede densa para pontuar as ações discretas do controlador.
## Pesos em ordem de camada, saída e entrada. Bias em ordem de camada e saída.
@export var contract_version: int = 1
@export var layers: PackedInt32Array
@export var weights: PackedFloat32Array
@export var biases: PackedFloat32Array

func is_compatible(version: int, inputs: int, outputs: int) -> bool:
	if contract_version != version or layers.size() < 2 or layers.size() > 5:
		return false
	if layers[0] != inputs or layers[-1] != outputs:
		return false
	var weight_count := 0
	var bias_count := 0
	for layer in range(1, layers.size()):
		if layers[layer] < 1 or layers[layer] > 256:
			return false
		weight_count += layers[layer - 1] * layers[layer]
		bias_count += layers[layer]
	if weights.size() != weight_count or biases.size() != bias_count:
		return false
	for parameter in weights:
		if not is_finite(parameter):
			return false
	for parameter in biases:
		if not is_finite(parameter):
			return false
	return true

func choose(observation: PackedFloat32Array, legal_actions: PackedInt32Array) -> int:
	var values := observation
	var weight_index := 0
	var bias_index := 0
	for layer in range(1, layers.size()):
		var output := PackedFloat32Array()
		output.resize(layers[layer])
		for neuron in output.size():
			var value := biases[bias_index]
			bias_index += 1
			for input in values:
				value += input * weights[weight_index]
				weight_index += 1
			output[neuron] = maxf(0.0, value) if layer < layers.size() - 1 else value
		values = output

	var best := -1
	var best_score := -INF
	for action in legal_actions:
		if is_finite(values[action]) and values[action] > best_score:
			best = action
			best_score = values[action]
	return best

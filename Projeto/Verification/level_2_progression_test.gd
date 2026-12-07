extends Node

const LEVEL_2 := preload("res://Scenes/Fases/Level_2.tscn")
const TRECHO := preload("res://Scripts/trecho_volta.gd")
const CAR := preload("res://Scenes/Carros/carro_azul.tscn")
const FLYING_ENEMY := "res://Scenes/Personagens/inimigoVoador.tscn"
const SKELETON_ENEMY := "res://Scenes/Personagens/inimigo_Esqueleto.tscn"
const DEVIL_ENEMY := "res://Scenes/Personagens/inimigo_diabo_voador.tscn"
const SECOND_CROSSING := "res://Scenes/Outros/esquina_bairro.tscn"
const THIRD_CROSSING := "res://Scenes/Outros/esquina_avenida.tscn"

var falhas := 0


func _ready() -> void:
	testar.call_deferred()


func conferir(ok: bool, mensagem: String) -> void:
	if not ok:
		falhas += 1
		printerr("FALHA: ", mensagem)


func testar() -> void:
	var fase = LEVEL_2.instantiate()
	(fase.get_node("Musica") as AudioStreamPlayer).autoplay = false
	fase.get_node("CarSpawnManager").auto_start = false
	get_tree().root.add_child(fase)
	await get_tree().process_frame

	var percurso = fase.get_node("Esteira/Percurso")
	conferir(percurso.paradas.size() == 2, "Level_2 mantém somente duas paradas de semáforo")
	conferir(fase.find_children("*", "Camera2D", true, false).is_empty(),
		"a fase mantém o percurso em tela fixa pela esteira")
	var paradas: Array[float] = []
	var modelos: Array[String] = []
	for esquina: Node2D in percurso.paradas:
		paradas.append(percurso._centro(esquina) - percurso.linha_de_parada)
		modelos.append(esquina.scene_file_path)
		var semaforo := esquina.find_child("Semáforo", true, false) as Sprite2D
		if semaforo == null:
			semaforo = esquina.find_child("Semaforo", true, false) as Sprite2D
		conferir(semaforo != null and semaforo.texture.resource_path.ends_with("Semaforo.png"),
			"cada esquina usa o sprite Semaforo.png")
	conferir(modelos == [SECOND_CROSSING, THIRD_CROSSING],
		"a primeira esquina foi removida e as antigas segunda e terceira foram mantidas")
	conferir(paradas.size() == 2 and paradas[0] < paradas[1],
		"as duas paradas avançam na ordem do percurso")

	var carros: Node2D = fase.get_node("Trafego")
	var carro := CAR.instantiate() as Node2D
	carro.set("CAR_SPEED", 500.0)
	carro.position = Vector2(700.0, 497.0)
	carros.add_child(carro)
	var carro_fora_da_tela := CAR.instantiate() as Node2D
	carro_fora_da_tela.position = Vector2(-301.0, 497.0)
	carros.add_child(carro_fora_da_tela)
	await get_tree().process_frame
	var x_inicial := carro.global_position.x
	fase.get_node("Esteira").call("_physics_process", 10000.0)
	conferir(fase.em_batalha and fase.indice_semaforo == 1,
		"a rota para automaticamente na antiga segunda esquina")
	conferir(fase.repor_inimigos, "a primeira sessão remanescente inicia a reposição")
	fase.rng.seed = 71329
	conferir(_paths_sorteados(fase.composicao_reposicao, fase.rng).size() == 2,
		"a primeira sessão sorteia voadores e esqueletos da própria composição")
	fase._processar_semaforo(0.016)
	var inimigos: Node = fase.get_node("Inimigos")
	conferir(_caminhos(inimigos) == [FLYING_ENEMY, SKELETON_ENEMY],
		"a primeira sessão remanescente inicia com voador e esqueleto")
	conferir(_todos_fora_da_tela(inimigos), "voador e esqueleto surgem fora da tela")
	fase._ao_chegar_na_esquina(percurso.paradas[0], false)
	conferir(inimigos.get_child_count() == 2,
		"uma chegada repetida não duplica os inimigos da sessão")
	await get_tree().physics_frame
	conferir(is_instance_valid(carro) and carro.global_position.x < x_inicial,
		"o carro continua se movendo durante a parada da esteira")
	fase._limpar_trafego_fora_da_tela()
	var removido_no_limite := not is_instance_valid(carro_fora_da_tela)
	if is_instance_valid(carro_fora_da_tela):
		removido_no_limite = carro_fora_da_tela.is_queued_for_deletion()
	conferir(removido_no_limite, "o carro só é removido ao ultrapassar o limite normal de limpeza")

	var inimigo_inicial: Node = inimigos.get_child(0)
	var id_inimigo_inicial := inimigo_inicial.get_instance_id()
	inimigo_inicial.queue_free()
	await get_tree().process_frame
	fase.ate_inimigo = fase.intervalo_reposicao
	fase._processar_semaforo(fase.intervalo_reposicao - 0.1)
	conferir(inimigos.get_child_count() == 1, "a reposição respeita o intervalo configurado")
	fase._processar_semaforo(0.2)
	var inimigo_reposto := false
	for inimigo: Node in inimigos.get_children():
		if inimigo.get_instance_id() != id_inimigo_inicial and [FLYING_ENEMY, SKELETON_ENEMY].has(inimigo.scene_file_path):
			inimigo_reposto = true
	conferir(inimigos.get_child_count() == 2 and inimigo_reposto and _todos_fora_da_tela(inimigos),
		"a reposição cria outro inimigo fora da tela após respeitar o intervalo")

	fase._finalizar_sessao_semaforo()
	await get_tree().process_frame
	fase.get_node("CarSpawnManager").stop_spawning()
	conferir(not fase.em_batalha and fase.get_node("Esteira").get("scrolling_enabled"),
		"a esteira retoma o percurso depois da primeira sessão")
	fase.get_node("Esteira").call("_physics_process", 10000.0)
	conferir(fase.em_batalha and fase.indice_semaforo == 2,
		"a rota para automaticamente na antiga terceira esquina")
	conferir(fase.repor_inimigos, "a segunda sessão remanescente repõe a composição após a leva inicial")
	fase.rng.seed = 94513
	conferir(_paths_sorteados(fase.composicao_reposicao, fase.rng).size() == 3,
		"a segunda sessão sorteia apenas os três inimigos definidos para ela")
	conferir(_caminhos(inimigos) == [SKELETON_ENEMY, FLYING_ENEMY, DEVIL_ENEMY],
		"a segunda sessão remanescente começa com esqueleto, voador e diabo")
	conferir(_todos_fora_da_tela(inimigos), "a composição mista também surge fora da tela")
	var esqueleto_inicial: Node = inimigos.get_child(0)
	var id_esqueleto_inicial := esqueleto_inicial.get_instance_id()
	esqueleto_inicial.queue_free()
	await get_tree().process_frame
	fase.ate_inimigo = 0.0
	fase._processar_semaforo(0.016)
	var caminhos_repostos := _caminhos(inimigos)
	var reposicao_permitida := false
	for inimigo: Node in inimigos.get_children():
		if inimigo.get_instance_id() != id_esqueleto_inicial and [SKELETON_ENEMY, FLYING_ENEMY, DEVIL_ENEMY].has(inimigo.scene_file_path):
			reposicao_permitida = true
	conferir(caminhos_repostos.size() == 3 and reposicao_permitida,
		"a reposição sorteia outro inimigo da composição do semáforo")
	conferir(_todos_fora_da_tela(inimigos), "inimigos repostos continuam surgindo fora da tela")

	fase.queue_free()
	await get_tree().process_frame
	print("LEVEL_2_PROGRESSION: ", falhas, " falhas")
	get_tree().quit(1 if falhas else 0)


func _caminhos(container: Node) -> Array[String]:
	var caminhos: Array[String] = []
	for inimigo: Node in container.get_children():
		caminhos.append(inimigo.scene_file_path)
	return caminhos


func _todos_fora_da_tela(container: Node) -> bool:
	var largura: float = get_viewport().get_visible_rect().size.x
	for inimigo: Node2D in container.get_children():
		if inimigo.global_position.x >= 0.0 and inimigo.global_position.x <= largura:
			return false
	return true


func _paths_sorteados(pool: Array[PackedScene], rng: RandomNumberGenerator) -> Dictionary:
	var vistos: Dictionary = {}
	for _i in 32:
		var cena := TRECHO.sortear_cena(pool, rng)
		if cena != null:
			vistos[cena.resource_path] = true
	return vistos

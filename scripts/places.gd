class_name Places
## Catalogo do menu e do comando "ir". Lugar novo: uma linha aqui e uma funcao em tools/build_places.gd.

const DIR := "res://scenes/places/"
const THUMBS := "res://assets/textures/places/"
## id, nome no menu, grupo, e: posicao e graus (cidade) ou cena [+ entrada alternativa]
const LIST := [
	{"id": "casa", "title": "Casa", "group": "Cidade", "pos": Vector3(6.1, 0.02, 5.35), "yaw": 53.0},
	{"id": "espelho", "title": "Espelho", "group": "Cidade", "pos": Vector3(1.0, 0, 1.0), "yaw": 8.0},
	{"id": "rua", "title": "Rua", "group": "Cidade", "pos": Vector3(1.45, 0, 8.6), "yaw": -100.0},
	{"id": "praca", "title": "Praça", "group": "Cidade", "pos": Vector3(-27, 0, 11.5), "yaw": 90.0},
	{"id": "silencioso", "title": "Bairro silencioso", "group": "Cidade", "pos": Vector3(37.5, 0, 9.0), "yaw": -72.0},
	{"id": "praia", "title": "Praia", "group": "Cidade"},
	{"id": "parque", "title": "Parque", "group": "Cidade"},
	{"id": "borda", "title": "Borda", "group": "Cidade", "pos": Vector3(60, 0, 12.5), "yaw": -85.0},
	{"id": "azulejos", "title": "Azulejos", "group": "Interiores", "scene": "azulejos"},
	{"id": "escritorio", "title": "Escritório", "group": "Interiores", "scene": "escritorio"},
	{"id": "diretoria", "title": "Diretoria", "group": "Interiores", "scene": "diretoria"},
	{"id": "corredor", "title": "Corredor âmbar", "group": "Interiores", "scene": "diretoria", "entry": "corredor"},
	{"id": "divisorias", "title": "Divisórias", "group": "Interiores", "scene": "divisorias"},
	{"id": "contencao", "title": "Contenção", "group": "Interiores", "scene": "contencao"},
	{"id": "capsulas", "title": "Cápsulas", "group": "Interiores", "scene": "capsulas"},
	{"id": "socorro", "title": "Socorro", "group": "Interiores", "scene": "socorro"},
	{"id": "garagem", "title": "Garagem", "group": "Interiores", "scene": "garagem"},
	{"id": "mercado", "title": "Mercado", "group": "Interiores", "scene": "mercado"},
	{"id": "galeria", "title": "Galeria", "group": "Interiores", "scene": "galeria"},
	{"id": "apartamento", "title": "Apartamento", "group": "Interiores", "scene": "apartamento"},
	{"id": "arquivo", "title": "Arquivo", "group": "Monumentos", "scene": "arquivo"},
	{"id": "nave", "title": "Nave", "group": "Monumentos", "scene": "nave"},
	{"id": "rotunda", "title": "Rotunda", "group": "Monumentos", "scene": "rotunda"},
	{"id": "patio", "title": "Pátio", "group": "Monumentos", "scene": "patio"},
	{"id": "vao", "title": "Vão", "group": "Monumentos", "scene": "vao"},
	{"id": "labirinto", "title": "Labirinto", "group": "Monumentos", "scene": "labirinto"},
	{"id": "cubos", "title": "Cubos", "group": "Exteriores", "scene": "cubos"},
	{"id": "avenida", "title": "Avenida", "group": "Exteriores", "scene": "avenida"},
	{"id": "estacionamento", "title": "Estacionamento", "group": "Exteriores", "scene": "estacionamento"},
	{"id": "vila", "title": "Vila", "group": "Exteriores", "scene": "vila"},
]


## Lugares que a semente poe na cidade: quem sabe onde ficam e town.arrival().
static func in_town(id: String) -> bool:
	return id.begins_with("rua:") or id in ["praia", "parque"]


static func find(id: String) -> Dictionary:
	for p: Dictionary in LIST:
		if p.id == id:
			return p
	return {}

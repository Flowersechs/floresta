"""Baixa os materiais fotografados do Poly Haven (CC0). Uso: python3 tools/fetch_assets.py PASTA_TEMP"""
import hashlib, json, os, sys, urllib.request as r
from concurrent.futures import ThreadPoolExecutor
SO = set(sys.argv[2:])  # nomes opcionais: baixa so esses
UA = {'User-Agent': 'asset-fetch'}
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets')
RAW = sys.argv[1]
TEX = {  # asset: [(mapa, formato, destino)]
    'forest_leaves_03': [('Diffuse', 'jpg', 'chao_folhas'), ('nor_gl', 'jpg', 'chao_folhas_n')],
    'leafy_grass': [('Diffuse', 'jpg', 'chao_grama'), ('nor_gl', 'jpg', 'chao_grama_n')],
    'brown_mud_leaves_01': [('Diffuse', 'jpg', 'chao_lama')],
    'mossy_rock': [('Diffuse', 'jpg', 'rocha')],
    'pine_bark': [('Diffuse', 'jpg', 'casca_pinho'), ('nor_gl', 'jpg', 'casca_pinho_n')],
    'bark_brown_02': [('Diffuse', 'jpg', 'casca_folhosa'), ('nor_gl', 'jpg', 'casca_folhosa_n')],
    'brown_planks_03': [('Diffuse', 'jpg', 'tabuas'), ('nor_gl', 'jpg', 'tabuas_n')],
    'farm_soil': [('Diffuse', 'jpg', 'terra_arada'), ('nor_gl', 'jpg', 'terra_arada_n')],
    'snow_03': [('Diffuse', 'jpg', 'neve')],
    'quarry_wall': [('Diffuse', 'jpg', 'caverna'), ('nor_gl', 'jpg', 'caverna_n')],
    'reed_roof_03': [('Diffuse', 'jpg', 'palha'), ('nor_gl', 'jpg', 'palha_n')],
    'fir_tree_01': [('twig_diff', 'png', 'raw:fir_d'), ('twig_alpha', 'png', 'raw:fir_a')],
    'tree_small_02': [('leaves_diff', 'png', 'raw:leaf_d'), ('leaves_alpha', 'png', 'raw:leaf_a')],
    'grass_medium_01': [('Diffuse', 'png', 'raw:grass_d'), ('Alpha', 'png', 'raw:grass_a')],
    'fern_02': [('Diffuse', 'png', 'raw:fern_d'), ('Alpha', 'png', 'raw:fern_a')],
    'nettle_plant': [('Diffuse', 'png', 'raw:nettle_d'), ('Alpha', 'png', 'raw:nettle_a')],
}
MODELS = ['boulder_01', 'rock_moss_set_01', 'tree_stump_01', 'wooden_axe_02', 'stone_fire_pit',
          'picke_dirty_01', 'watering_can_metal_01', 'wooden_lantern_01', 'sweet_potato', 'yellow_onion',
          'wine_barrel_01', 'wooden_crate_01', 'wicker_basket_01', 'wooden_bucket_01', 'WoodenTable_01', 'wooden_stool_01', 'painted_wooden_bench',
          'jug_01', 'brass_pot_01', 'wooden_ladder', 'Shelf_01']

def get(url):
    return r.urlopen(r.Request(url, headers=UA), timeout=60).read()
def save(info, path):
    data = get(info['url'])
    assert hashlib.md5(data).hexdigest() == info['md5'], path
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, 'wb').write(data)
def job(name):
    f = json.loads(get('https://api.polyhaven.com/files/' + name))
    for m, ext, out in TEX.get(name, []):
        info = f[m]['1k'].get(ext) or f[m]['1k']['jpg']
        real = info['url'].rsplit('.', 1)[1]
        save(info, os.path.join(RAW, out[4:] + '.' + real) if out.startswith('raw:') else os.path.join(ROOT, 'tex', out + '.' + real))
    if name in MODELS:
        g = f['gltf']['1k']['gltf']
        save(g, f'{RAW}/{name}/{name}.gltf')
        for p, i in g['include'].items(): save(i, f'{RAW}/{name}/{p}')
    return name
with ThreadPoolExecutor(8) as ex:
    for n in ex.map(job, [n for n in [*TEX, *MODELS] if not SO or n in SO]): print('ok', n)

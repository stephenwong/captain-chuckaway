"""Keeps the crew's art small, so the repository stays small too.

    uv run --no-project --with pillow python tools/crew/slim.py game/crew/captain.glb game/ui/pip/tired.png ...

A model's textures move out of its .glb and into .webp files beside it, so each picture is stored once.
crew_bake.export does this by itself. Colours are squeezed a little. Bumps and shine are kept exact, because squeezing
mixes up their channels. A model that is already slim is left alone.

A portrait of Pip or Clause turns from .png into .webp, which is what the game loads. Do this each time one is drawn again.
Never do it to the captain's portraits, because the game loads those as .png.
"""
import io
import json
import struct
import sys
from pathlib import Path

from PIL import Image

WEBP = 'EXT_texture_webp'
SQUEEZED = ('col', 'glow')          # these are only looked at, so they can lose a little
SIZES = dict(glow=1024)             # the most dots a picture needs; the others keep the size they were baked at


def slim_portrait(path):
    path = Path(path); Image.open(path).convert('RGBA').save(path.with_suffix('.webp'), quality=95, alpha_quality=100, method=6); path.unlink()


def slim(path):
    path = Path(path); data = path.read_bytes(); long = struct.unpack('<I', data[12:16])[0]
    doc = json.loads(data[20:20 + long]); body = data[28 + long:]; views = doc['bufferViews']
    inside = [im for im in doc.get('images', []) if 'bufferView' in im]
    if not inside:
        return
    gone = set()
    for im in inside:
        view = views[im['bufferView']]; start = view.get('byteOffset', 0); kind = im['name'].split('_')[-1]
        picture = Image.open(io.BytesIO(body[start:start + view['byteLength']])).convert('RGB'); most = SIZES.get(kind, picture.width)
        if picture.width > most:
            picture = picture.resize((most, most), Image.BOX)
        name = f'{path.stem}_{kind}.webp'; picture.save(path.with_name(name), lossless=kind not in SQUEEZED, quality=95, method=6)
        gone.add(im.pop('bufferView')); im.update(uri=name, mimeType='image/webp')
    for texture in doc['textures']:
        texture['extensions'] = {WEBP: {'source': texture.pop('source')}}
    for key in ('extensionsUsed', 'extensionsRequired'):
        doc[key] = sorted({*doc.get(key, []), WEBP})
    packed = b''; new = {}; kept = []
    for i, view in enumerate(views):            # close the holes that the pictures left
        if i in gone:
            continue
        start = view.get('byteOffset', 0); packed += b'\0' * (-len(packed) % 4); new[i] = len(kept)
        kept.append({**view, 'byteOffset': len(packed)}); packed += body[start:start + view['byteLength']]
    for accessor in doc['accessors']:
        if 'bufferView' in accessor:
            accessor['bufferView'] = new[accessor['bufferView']]
        if 'sparse' in accessor:
            raise SystemExit(f'{path}: sparse numbers are not handled')
    packed += b'\0' * (-len(packed) % 4); doc['bufferViews'] = kept; doc['buffers'] = [dict(byteLength=len(packed))]
    head = json.dumps(doc, separators=(',', ':')).encode(); head += b' ' * (-len(head) % 4)
    path.write_bytes(struct.pack('<4sII', b'glTF', 2, 28 + len(head) + len(packed)) + struct.pack('<I4s', len(head), b'JSON') + head
                     + struct.pack('<I4s', len(packed), b'BIN\0') + packed)


if __name__ == '__main__':
    for model in sys.argv[1:]:
        if model.endswith('.png'):
            slim_portrait(model)
        else:
            slim(model)


from PIL import Image
import sys

img_path = r'C:\Users\albah\.gemini\antigravity\brain\f31e9c93-18d1-443f-9065-e1d36a2dba8d\aqeeldm_icon_1779732715652.png'
img = Image.open(img_path).convert('RGBA')
icon_sizes = [(16,16), (32,32), (48,48), (64,64), (128,128), (256,256)]
img.save(r'f:\Aqeel DM\aeroget\windows\runner\resources\app_icon.ico', format='ICO', sizes=icon_sizes)

for size in [16, 32, 48, 128]:
    resized = img.resize((size, size), Image.Resampling.LANCZOS)
    resized.save(f'f:\\Aqeel DM\\aeroget\\browser-extension\\icons\\icon{size}.png', format='PNG')


# sheet.sh DIR name name name name > one picture of four pages
D=$1; shift; python3 - "$D" "$@" <<'P'
import sys
from PIL import Image
d,n=sys.argv[1],sys.argv[2:]
im=Image.new("RGB",(1960,640*((len(n)+1)//2)))
for j,x in enumerate(n): im.paste(Image.open(f"{d}/{x}.png"),((j%2)*980,(j//2)*640))
im.save(f"{d}/_{n[0]}.png")
P

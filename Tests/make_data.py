"""Creates the sample files and the throwaway test certificate. Nothing here is a real manga or a real key."""
import io, os, subprocess, zipfile
from PIL import Image

os.makedirs("data/lib/Série Ação", exist_ok=True); os.makedirs("data/lib/Imagens soltas", exist_ok=True)

def im(fmt, w=600, h=900):
    b = io.BytesIO(); Image.effect_noise((w, h), 30).convert("RGB").save(b, fmt); return b.getvalue()

with zipfile.ZipFile("data/lib/Série Ação/Cap 2.cbz", "w", zipfile.ZIP_DEFLATED) as z:
    for n in (10, 2, 1):
        z.writestr(f"p{n}.jpg", im("JPEG"))
    z.writestr("__MACOSX/._p1.jpg", b"x"); z.writestr("ComicInfo.xml", "<x/>"); z.writestr("ação/p3.webp", im("WEBP"))
with zipfile.ZipFile("data/lib/Série Ação/Cap 10.cbz", "w") as z:
    z.writestr("a.png", im("PNG", 200, 300))
with zipfile.ZipFile("data/lib/z64.cbz", "w") as z, z.open("big.jpg", "w", force_zip64=True) as f:
    f.write(im("JPEG"))
d = open("data/lib/Série Ação/Cap 10.cbz", "rb").read()
open("data/lib/junkfront.cbz", "wb").write(b"JUNK" * 100 + d)
open("data/lib/truncated.cbz", "wb").write(d[: len(d) // 2])
open("data/lib/empty.cbz", "wb").close()
for i in (1, 2):
    open(f"data/lib/Imagens soltas/{i}.jpg", "wb").write(im("JPEG"))

run = lambda c: subprocess.run(c, check=True, cwd="data", stderr=subprocess.DEVNULL)
run("openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-384 -nodes -days 3650 -keyout ca.key -out ca.pem -subj".split() + ["/CN=Test Root"])
run("openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -keyout srv.key -out srv.csr -subj /CN=test".split())
open("data/ext", "w").write("subjectAltName=DNS:api.mangadex.org,DNS:uploads.mangadex.org,DNS:*.mangadex.network")
run("openssl x509 -req -in srv.csr -CA ca.pem -CAkey ca.key -CAcreateserial -days 3650 -extfile ext -out srv.pem".split())

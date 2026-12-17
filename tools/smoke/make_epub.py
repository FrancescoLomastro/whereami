import sys
import zipfile

paragraphs = "".join(
    f"<p>Paragrafo {i}. Il protagonista cammina nel bosco e ricorda la sua infanzia, "
    f"poi torna al presente.</p>"
    for i in range(1, 400)
)
container = (
    '<?xml version="1.0"?><container version="1.0" '
    'xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles>'
    '<rootfile full-path="c.opf" media-type="application/oebps-package+xml"/>'
    "</rootfiles></container>"
)
opf = (
    '<?xml version="1.0"?><package xmlns="http://www.idpf.org/2007/opf" version="2.0" '
    'unique-identifier="id"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/">'
    "<dc:title>Libro di Prova</dc:title><dc:creator>Autore Test</dc:creator>"
    '<dc:language>it</dc:language><dc:identifier id="id">x1</dc:identifier></metadata>'
    '<manifest><item id="c1" href="c1.xhtml" media-type="application/xhtml+xml"/></manifest>'
    '<spine><itemref idref="c1"/></spine></package>'
)
body = (
    '<?xml version="1.0"?><html xmlns="http://www.w3.org/1999/xhtml"><head><title>c</title>'
    f"</head><body><h1>Capitolo 1</h1>{paragraphs}</body></html>"
)
with zipfile.ZipFile(sys.argv[1], "w") as z:
    z.writestr("mimetype", "application/epub+zip", compress_type=zipfile.ZIP_STORED)
    z.writestr("META-INF/container.xml", container)
    z.writestr("c.opf", opf)
    z.writestr("c1.xhtml", body)

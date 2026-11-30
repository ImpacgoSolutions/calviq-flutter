# Renders calviq_brochure.html to a print PDF (A5 + 3 mm bleed) and PNG previews.
import asyncio, os, pathlib
from playwright.async_api import async_playwright
import pymupdf

HERE = pathlib.Path(__file__).parent
import sys
SRC = sys.argv[1] if len(sys.argv) > 1 else 'calviq_brochure.html'
OUT = HERE / (sys.argv[2] if len(sys.argv) > 2 else 'IMPACGO_CalviQ_Brochure_A5_Print_Light.pdf')
PREV = HERE / (sys.argv[3] if len(sys.argv) > 3 else 'preview')

async def main():
    async with async_playwright() as p:
        b = await p.chromium.launch()
        pg = await b.new_page()
        await pg.goto((HERE / SRC).as_uri())
        await pg.wait_for_load_state('networkidle')
        await pg.evaluate('document.fonts.ready')
        await pg.wait_for_function("document.fonts.check('600 12px Inter') && document.fonts.check('400 12px Inter')", timeout=20000)
        print('Inter loaded:', await pg.evaluate("document.fonts.check('700 12px Inter')"))
        await pg.pdf(path=str(OUT), width='154mm', height='216mm', print_background=True,
                     margin={'top': '0', 'right': '0', 'bottom': '0', 'left': '0'}, prefer_css_page_size=True)
        await b.close()
    d = pymupdf.open(OUT)
    d.set_metadata({'title': 'IMPACGO CalviQ Brochure', 'author': 'Impacgo Solutions',
                    'subject': 'CalviQ - Dairy Farm Management System', 'creator': 'Chromium'})
    d.saveIncr()
    PREV.mkdir(exist_ok=True)
    for i, pgx in enumerate(d):
        pgx.get_pixmap(dpi=110).save(str(PREV / f'p{i+1}.png'))
    print('pages', len(d), 'size mm', round(d[0].rect.width / 72 * 25.4, 1), round(d[0].rect.height / 72 * 25.4, 1),
          'MB', round(OUT.stat().st_size / 1e6, 2))

asyncio.run(main())

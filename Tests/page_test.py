import asyncio,os
from playwright.async_api import async_playwright
U='/tmp/mangapad-tests/up/Minha Série'
async def main():
    async with async_playwright() as p:
        b=await p.chromium.launch(args=['--no-proxy-server']); bad=0
        for scheme in ('light','dark'):
            c=await b.new_context(viewport={'width':1000,'height':900},color_scheme=scheme); g=await c.new_page(); errs=[]; g.on('pageerror',lambda e:errs.append(str(e))); g.on('console',lambda m:errs.append(m.text) if m.type=='error' and '409' not in m.text and '422' not in m.text and 'ERR_CONN' not in m.text else None)
            def ok(n,v):
                nonlocal bad; print('ok  ' if v else 'FAIL',n); bad+=not v
            await g.goto('http://127.0.0.1:8080/'); await g.wait_for_selector('#list *')
            if scheme=='light':
                await g.set_input_files('#inD',U); await g.wait_for_function("document.getElementById('qtitle').textContent.includes('com falha')")
                t=await g.inner_text('#queue'); ok('folder sent; broken file explained',t.count('Enviado')==2 and 'CBZ/ZIP válido' in t); ok('CBR named as not sent','livro.cbr' in await g.inner_text('#ignored') and 'ComicInfo' not in await g.inner_text('#ignored'))
                await g.screenshot(path='/tmp/mangapad-tests/p1.png')
                await g.set_input_files('#inF',['/tmp/mangapad-tests/ok.pdf','data/lib/Imagens soltas/1.jpg','data/lib/Imagens soltas/2.jpg']); await g.wait_for_function("[...document.querySelectorAll('#list span.n')].length==3&&!document.getElementById('qstop').offsetParent"); ok('PDF and images sent',sorted(await g.eval_on_selector_all('#list span.n','e=>e.map(x=>x.textContent)'))==['1.jpg','2.jpg','ok.pdf'])
                await g.click('#list button.n:has-text("Minha Série")'); await g.click('#list button.n:has-text("Vol 1")'); await g.wait_for_selector('text=Cap 10.cbz'); names=await g.eval_on_selector_all('#list span.n','e=>e.map(x=>x.textContent)'); ok('subfolder kept, natural order',names==['Cap 2.cbz','Cap 10.cbz'])
                await g.set_input_files('#inF',[U+'/Vol 1/Cap 2.cbz',U+'/Vol 1/Cap 10.cbz']); await g.wait_for_selector('#dlg[open]'); await g.screenshot(path='/tmp/mangapad-tests/p2.png'); await g.check('#da'); await g.click('#db button:has-text("Manter os dois")'); await g.wait_for_selector('#list span.n:has-text("Cap 10 (2).cbz")'); ok('keep both, for all',True); ok('dialog closed',not await g.is_visible('#dlg'))
                await g.click('#list li:has-text("Cap 10 (2)") button:has-text("Renomear")'); await g.fill('#di','Extra "1" <b>'); await g.keyboard.press('Enter'); await g.wait_for_selector('#list span.n:has-text("Extra")'); ok('rename with Enter, odd characters shown as text',(await g.inner_text('#list li:has-text("Extra") .n'))=='Extra "1" <b>.cbz')
                await g.click('#list li:has-text("Extra") button:has-text("Apagar")'); await g.keyboard.press('Escape'); ok('Esc cancels delete',await g.is_visible('#list li:has-text("Extra")')); await g.click('#list li:has-text("Extra") button:has-text("Apagar")'); await g.click('#db button:has-text("Apagar")'); await g.wait_for_selector('#list li:has-text("Extra")',state='detached'); ok('delete',True)
                await g.click('#mk'); await g.fill('#di','Nova'); await g.keyboard.press('Enter'); await g.wait_for_selector('#list button.n:has-text("Nova")'); ok('new folder',True)
                # drag and drop
                dt=await g.evaluate_handle("()=>{const d=new DataTransfer();const c=new Uint8Array(10);d.items.add(new File([c],'solta.jpg'));return d}"); await g.dispatch_event('body','drop',{'dataTransfer':dt}); await g.wait_for_selector('#list span.n:has-text("solta.jpg")'); ok('drag and drop',True)
            else:
                await g.set_viewport_size({'width':390,'height':800}); await g.wait_for_timeout(300); await g.screenshot(path='/tmp/mangapad-tests/p3.png'); ok('no sideways scroll on a phone',await g.evaluate('document.documentElement.scrollWidth<=innerWidth'))
                os.system('pkill -x srv'); await g.wait_for_timeout(500); await g.click('#mk'); await g.fill('#di','z'); await g.keyboard.press('Enter'); await g.wait_for_selector('#off:not([hidden])'); ok('says when the iPad is unreachable',True); await g.click('#db button'); await g.set_input_files('#inF',[U+'/Vol 1/Cap 2.cbz',U+'/Vol 1/Cap 10.cbz']); await g.wait_for_function("document.getElementById('qtitle').textContent.includes('2 com falha')"); ok('failed files offer a retry',await g.locator('#queue button').count()==2)
            ok('no page errors '+str(errs[:3]),not errs)
        print('problems',bad); await b.close(); return bad
raise SystemExit(1 if asyncio.run(main()) else 0)

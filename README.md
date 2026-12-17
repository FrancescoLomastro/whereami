# Where am I? - plugin KOReader con AI anti-spoiler

Plugin per KOReader (Kindle) che, mentre si legge, risponde a "cosa sta succedendo adesso?" usando solo il testo letto fino alla pagina corrente. Si sviluppa a feature, una alla volta.

## Stato

| # | Feature | Stato |
|---|---|---|
| 1 | Pulsante "Where am I?" nel popup di selezione, menu impostazioni vuoto | Fatta |
| 2 | Contesto del libro (metadati e testo fino alla pagina corrente) | |
| 3 | Impostazioni salvate su disco e relativo menu | |
| 4 | Client verso l'AI | |
| 5 | Risposta rapida | |
| 6 | Chat con cronologia | |

Ora il pulsante mostra solo il testo selezionato in un messaggio.

## Struttura

```
whereami.koplugin/
  _meta.lua                    nome e descrizione del plugin
  main.lua                     collega i pezzi, nessuna logica
  wa/                          moduli del plugin (cartella propria per evitare scontri di nomi con altri plugin)
    ui/selection_button.lua    pulsante nel popup di selezione
    ui/settings_menu.lua       voce di menu con le impostazioni (vuota)
    features/quick_answer.lua  risposta rapida (segnaposto)
tools/
  run-emulator.sh              avvia l'emulatore KOReader con il plugin
  smoke-test.sh                test automatico senza schermo
  check_syntax.py              controllo sintassi Lua (pip install lupa)
```

I `require` dei moduli vanno in cima ai file: KOReader toglie la cartella del plugin dai percorsi di ricerca dopo il caricamento, quindi un `require` dentro una funzione non troverebbe i file.

## Provare nell'emulatore (WSL2)

Una tantum su Windows 11: in PowerShell da amministratore `wsl --install -d Ubuntu`, poi in Ubuntu `sudo apt update && sudo apt install -y curl xz-utils python3`. In VS Code installa l'estensione WSL e apri la cartella `whereami` in WSL.

```bash
bash tools/run-emulator.sh [/percorso/libro.epub]
```

Il primo avvio scarica KOReader v2026.07.1 (circa 30 MB). Tieni premuto su una parola: nel popup compare "Where am I?". Il menu delle impostazioni e in alto > Strumenti > More tools > Where am I?.

KOReader non ricarica i plugin a caldo: dopo ogni modifica chiudi l'emulatore e rilancia lo script.

## Verifiche

```bash
python3 tools/check_syntax.py whereami.koplugin   # sintassi
bash tools/smoke-test.sh                          # plugin, pulsante, azione, menu (senza schermo, circa 10 s)
```

Lo smoke test verifica nel vero KOReader che il plugin si carichi, che il pulsante sia registrato, che il suo tocco apra il messaggio con il testo selezionato e che la voce di menu si costruisca. Non verifica l'aspetto grafico.

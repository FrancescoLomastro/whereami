# Where am I? - plugin KOReader con spiegazione AI senza spoiler

Plugin per KOReader (testato in emulatore, pensato per Kindle). Mentre leggi, selezioni una parola qualsiasi e tocchi **Where am I?** nel popup: il plugin invia a un servizio AI i metadati del libro e le pagine fino alla pagina corrente (pagina 0) piu un numero configurabile di pagine precedenti, e mostra la spiegazione di cosa sta succedendo. Poi puoi continuare con altre domande, come in una chat. Mai testo oltre la pagina corrente.

Il secondo strumento, **Illustrate**, trasforma una descrizione (un personaggio, un oggetto, un paesaggio) in un'immagine, e le salva in un archivio per libro.

Versione corrente: vedi `CHANGELOG.md`.

## Installazione

Copia la cartella `whereami.koplugin/` in `koreader/plugins/` sul dispositivo e riavvia KOReader (guida KOReader, cap. 12.1). Dalla pagina Releases scarichi lo zip gia pronto. Per aggiornare un'installazione esistente: `docs/AGGIORNAMENTO-KINDLE.md`.

## Prima configurazione

Menu in alto, Strumenti, More tools, **Where am I?**:

1. **Provider**: Google AI Studio, OpenRouter o Groq.
2. **Token**: "Add token" e incolla la chiave del provider. I token usati restano in elenco con provider e data, cosi cambiando provider non li reinserisci.
3. **Model**: la lista si carica da sola scegliendo un token. I modelli sono ordinati prima i gratuiti (`[free]`), poi quelli senza informazione, poi quelli a pagamento (`[paid]`). "Refresh list" la ricarica.

Altre impostazioni: **Quick prompt** (modificabile, con i segnaposto `{metadata}`, `{language}`, `{context}`), **Answer language** (predefinita: Italian), **Pages before** (quante pagine precedenti inviare, predefinito 3).

## Illustrazioni

1. Seleziona la descrizione con la modalita **Select and highlight** di KOReader (pressione lunga sulla prima parola, giri pagina, tocchi l'ultima parola): puo coprire piu pagine. Attivando "Impostazioni, Taps and gestures, Long-press on text, Select and highlight" bastano due tocchi.
2. Nel popup tocca **Illustrate**. Il modello di testo riassume il brano in un prompt visivo, il modello di immagini lo disegna.
3. Chiudi l'immagine e scegli: **Save** (chiede il nome), **Retry** o **Discard**.

Configurazione, nel menu **Illustrations** (accanto a Where am I? in More tools): **Image token** (Account ID e API token di Cloudflare Workers AI in due campi, con "Test active token"), **Image model** (predefinito `@cf/black-forest-labs/flux-1-schnell`; la lista si carica da sola scegliendo un token, oppure con "Refresh list"), **Illustration style** (predefinito: inchiostro in bianco e nero, adatto all'e-ink). Il token del testo resta separato.

Cloudflare non ha modelli gratuiti e a pagamento: c'e una quota di 10.000 neuroni al giorno uguale per tutti i modelli. La lista li ordina quindi per peso: **[light]** fanno molte immagini al giorno nella quota gratuita, i senza etichetta sono sconosciuti, **[heavy]** ne fanno poche. Le etichette vengono da un elenco scritto a mano dal listino letto il 2026-12-19. I modelli FLUX.2 non compaiono, perche richiedono un invio multipart che il plugin non fa ancora; "Other model" permette di scrivere un id a mano.

L'archivio sta nella cartella sidecar del libro (`libro.sdr/whereami/`) e segue il libro. **Illustrations of this book** apre una griglia a pagine con le anteprime e il nome sotto ognuna (si scorre con i pulsanti Previous e Next o con uno swipe orizzontale). Toccando un'anteprima si apre l'immagine, poi: View again, Rename, Retry (sostituisce la vecchia o tiene entrambe), Go to the passage, Delete. La selezione puo avere al massimo 6000 caratteri.

## Limiti noti

- Solo libri EPUB e altri formati reflowable. I PDF non sono supportati.
- Il testo delle pagine esce dal dispositivo verso il provider scelto. Sul livello gratuito di Google i contenuti possono essere usati per migliorare i prodotti Google (pagina prezzi Gemini). I termini di Google contengono una clausola sull'uso nello Spazio economico europeo: leggi `docs/PUBBLICAZIONE.md`.
- Illustrate: solo Cloudflare Workers AI, solo EPUB e altri formati reflowable. Il token delle immagini e quello del testo sono separati.
- I token sono salvati in chiaro in `koreader/settings/whereami.lua`. Usa chiavi dedicate e revocabili.
- Etichette free/paid: per Google vengono da un elenco scritto a mano dal listino letto in data 2026-12-17, per OpenRouter dal prezzo dichiarato nella lista dei modelli, per Groq non ci sono etichette.

## Sviluppo

```
whereami.koplugin/   il plugin (13 file Lua)
tools/                    emulatore, test automatico, creazione dello zip
docs/                     guide di aggiornamento e pubblicazione
```

```bash
bash tools/run-emulator.sh [libro.epub]      # emulatore KOReader (WSL2/Linux)
bash tools/smoke-test.sh                     # test automatico senza schermo
python3 tools/check_syntax.py whereami.koplugin
python3 tools/test_logic.py                  # test di prompt, archivio e client immagini (serve lupa)
python3 tools/build_release.py               # crea dist/whereami-vX.Y.zip
```

I `require` dei moduli del plugin stanno in cima ai file: KOReader toglie la cartella del plugin dai percorsi di ricerca dopo il caricamento, quindi un `require` dentro una funzione non troverebbe i file.

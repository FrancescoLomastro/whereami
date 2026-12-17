# Where am I? - plugin KOReader con spiegazione AI senza spoiler

Plugin per KOReader (testato in emulatore, pensato per Kindle). Mentre leggi, selezioni una parola qualsiasi e tocchi **Where am I?** nel popup: il plugin invia a un servizio AI i metadati del libro e le pagine fino alla pagina corrente (pagina 0) piu un numero configurabile di pagine precedenti, e mostra la spiegazione di cosa sta succedendo. Poi puoi continuare con altre domande, come in una chat. Mai testo oltre la pagina corrente.

Versione corrente: vedi `CHANGELOG.md`.

## Installazione

Copia la cartella `whereami.koplugin/` in `koreader/plugins/` sul dispositivo e riavvia KOReader (guida KOReader, cap. 12.1). Dalla pagina Releases scarichi lo zip gia pronto. Per aggiornare un'installazione esistente: `docs/AGGIORNAMENTO-KINDLE.md`.

## Prima configurazione

Menu in alto, Strumenti, More tools, **Where am I?**:

1. **Provider**: Google AI Studio, OpenRouter o Groq.
2. **Token**: "Add token" e incolla la chiave del provider. I token usati restano in elenco con provider e data, cosi cambiando provider non li reinserisci.
3. **Model**: la lista si carica da sola scegliendo un token. I modelli sono ordinati prima i gratuiti (`[free]`), poi quelli senza informazione, poi quelli a pagamento (`[paid]`). "Refresh list" la ricarica.

Altre impostazioni: **Quick prompt** (modificabile, con i segnaposto `{metadata}`, `{language}`, `{context}`), **Answer language** (predefinita: Italian), **Pages before** (quante pagine precedenti inviare, predefinito 3).

## Limiti noti

- Solo libri EPUB e altri formati reflowable. I PDF non sono supportati.
- Il testo delle pagine esce dal dispositivo verso il provider scelto. Sul livello gratuito di Google i contenuti possono essere usati per migliorare i prodotti Google (pagina prezzi Gemini). I termini di Google contengono una clausola sull'uso nello Spazio economico europeo: leggi `docs/PUBBLICAZIONE.md`.
- I token sono salvati in chiaro in `koreader/settings/whereami.lua`. Usa chiavi dedicate e revocabili.
- Etichette free/paid: per Google vengono da un elenco scritto a mano dal listino letto in data 2026-12-17, per OpenRouter dal prezzo dichiarato nella lista dei modelli, per Groq non ci sono etichette.

## Sviluppo

```
whereami.koplugin/   il plugin (8 file Lua)
tools/                    emulatore, test automatico, creazione dello zip
docs/                     guide di aggiornamento e pubblicazione
```

```bash
bash tools/run-emulator.sh [libro.epub]      # emulatore KOReader (WSL2/Linux)
bash tools/smoke-test.sh                     # test automatico senza schermo
python3 tools/check_syntax.py whereami.koplugin
python3 tools/build_release.py               # crea dist/whereami-vX.Y.zip
```

I `require` dei moduli del plugin stanno in cima ai file: KOReader toglie la cartella del plugin dai percorsi di ricerca dopo il caricamento, quindi un `require` dentro una funzione non troverebbe i file.

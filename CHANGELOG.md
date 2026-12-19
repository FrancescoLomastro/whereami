# Changelog

## 1.1

- Nuovo pulsante "Illustrate" nel popup di selezione: da una descrizione (anche su piu pagine) nasce un'immagine. Due passaggi: il modello di testo scrive il prompt visivo, Cloudflare Workers AI disegna.
- Token, modello e stile delle immagini separati da quelli del testo, in un menu a parte ("Illustrations"). Il token ha due campi (Account ID e API token) e un pulsante "Test active token".
- Elenco dei modelli di immagini caricato da Cloudflare, ordinato per peso ([light], poi sconosciuti, poi [heavy]). "Test active token" ricarica l'elenco e prova cosi anche il token.
- Archivio per libro, sfogliabile in una griglia di anteprime con il nome sotto, nella cartella sidecar: nome obbligatorio, rinomina, elimina, salto al brano, Riprova (sostituisce o tiene entrambe).
- Aggiornando dalla 1.0: copia la cartella `whereami.koplugin/` sopra la vecchia. Le impostazioni esistenti restano valide.

## 1.0

Prima versione.

- Pulsante "Where am I?" nel popup che compare selezionando del testo.
- Contesto: pagina corrente (pagina 0) piu N pagine precedenti, senza mai testo oltre la pagina corrente. Funziona anche sulla prima e sull'ultima pagina del libro.
- Metadati del libro (titolo, autore, lingua, capitolo) nel messaggio.
- Chat: dopo la risposta si possono fare altre domande, con la conversazione mantenuta in memoria.
- Provider: Google AI Studio, OpenRouter, Groq. Registro dei token con provider e data. Elenco dei modelli caricato dal provider, con etichette free e paid.
- Impostazioni: prompt modificabile con segnaposto, lingua di risposta, numero di pagine precedenti.

Aggiornando da una versione precedente: non esiste una versione precedente.
